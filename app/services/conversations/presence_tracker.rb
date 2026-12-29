module Conversations
  class PresenceTracker
    DEFAULT_TTL = 45
    CACHE_EXPIRY = 90.seconds
    LAST_SEEN_EXPIRY = 30.days

    class << self
      def touch(conversation, token, ttl: DEFAULT_TTL)
        return false if conversation.nil? || token.blank?

        now = Time.current.to_i
        expires_at = now + ttl.to_i

        room_key = conversation_cache_key(conversation.app_id, conversation.id)
        room_entries = active_entries(store.read(room_key), now)
        was_room_offline = room_entries.empty?
        room_entries[token.to_s] = expires_at
        store.write(room_key, room_entries, expires_in: CACHE_EXPIRY)

        contact_key = contact_cache_key(conversation.app_id, conversation.contact_id)
        contact_entries = active_entries(store.read(contact_key), now)
        contact_entries[token.to_s] = expires_at
        store.write(contact_key, contact_entries, expires_in: CACHE_EXPIRY)

        store.write(last_seen_cache_key(conversation.app_id, conversation.contact_id), now, expires_in: LAST_SEEN_EXPIRY)

        was_room_offline
      end

      def leave(conversation, token)
        return false if conversation.nil? || token.blank?

        now = Time.current.to_i
        token_str = token.to_s

        room_key = conversation_cache_key(conversation.app_id, conversation.id)
        room_entries = active_entries(store.read(room_key), now)
        room_entries.delete(token_str)
        went_room_offline = room_entries.empty?
        if went_room_offline
          store.delete(room_key)
        else
          store.write(room_key, room_entries, expires_in: CACHE_EXPIRY)
        end

        contact_key = contact_cache_key(conversation.app_id, conversation.contact_id)
        contact_entries = active_entries(store.read(contact_key), now)
        contact_entries.delete(token_str)
        if contact_entries.empty?
          store.delete(contact_key)
        else
          store.write(contact_key, contact_entries, expires_in: CACHE_EXPIRY)
        end

        store.write(last_seen_cache_key(conversation.app_id, conversation.contact_id), now, expires_in: LAST_SEEN_EXPIRY)

        went_room_offline
      end

      def present?(conversation)
        return false if conversation.nil?

        now = Time.current.to_i
        active_entries(store.read(conversation_cache_key(conversation.app_id, conversation.id)), now).any?
      end

      def contact_online?(app_id, contact_id)
        return false if app_id.nil? || contact_id.nil?

        now = Time.current.to_i
        active_entries(store.read(contact_cache_key(app_id, contact_id)), now).any?
      end

      def state_for(conversation)
        return { state: "offline", online: false, contact_online: false, last_seen_at: nil } if conversation.nil?

        now = Time.current.to_i
        room_live = active_entries(store.read(conversation_cache_key(conversation.app_id, conversation.id)), now).any?
        app_online = room_live || active_entries(store.read(contact_cache_key(conversation.app_id, conversation.contact_id)), now).any?
        last_seen_epoch = store.read(last_seen_cache_key(conversation.app_id, conversation.contact_id))
        last_seen_at = last_seen_epoch.present? ? Time.at(last_seen_epoch.to_i).utc : nil

        state = if room_live
          "live"
        elsif app_online
          "online"
        else
          "offline"
        end

        {
          state: state,
          online: room_live,
          contact_online: app_online,
          last_seen_at: last_seen_at
        }
      end

      def states_for(conversations)
        list = Array(conversations)
        return {} if list.empty?

        now = Time.current.to_i
        room_keys = list.each_with_object({}) { |c, h| h[conversation_cache_key(c.app_id, c.id)] = c }
        contact_keys = list.each_with_object({}) { |c, h| h[contact_cache_key(c.app_id, c.contact_id)] = [ c.app_id, c.contact_id ] }
        seen_keys = list.each_with_object({}) { |c, h| h[last_seen_cache_key(c.app_id, c.contact_id)] = [ c.app_id, c.contact_id ] }

        room_values = store.read_multi(*room_keys.keys)
        contact_values = store.read_multi(*contact_keys.keys)
        seen_values = store.read_multi(*seen_keys.keys)

        list.each_with_object({}) do |conv, result|
          room_live = active_entries(room_values[conversation_cache_key(conv.app_id, conv.id)], now).any?
          app_online = room_live || active_entries(contact_values[contact_cache_key(conv.app_id, conv.contact_id)], now).any?
          seen_epoch = seen_values[last_seen_cache_key(conv.app_id, conv.contact_id)]
          last_seen_at = seen_epoch.present? ? Time.at(seen_epoch.to_i).utc : nil

          state = if room_live
            "live"
          elsif app_online
            "online"
          else
            "offline"
          end

          result[conv.id] = {
            state: state,
            online: room_live,
            contact_online: app_online,
            last_seen_at: last_seen_at
          }
        end
      end

      def present_ids(conversations)
        states_for(conversations).each_with_object(Set.new) do |(conv_id, info), set|
          set << conv_id if info[:state] == "live"
        end
      end

      def clear_all!
        @fallback_store&.clear
      end

      def store
        if Rails.cache.is_a?(ActiveSupport::Cache::NullStore)
          @fallback_store ||= ActiveSupport::Cache::MemoryStore.new
        else
          Rails.cache
        end
      end

      private

      def conversation_cache_key(app_id, conversation_id)
        "conv_presence:#{app_id}:#{conversation_id}"
      end

      def contact_cache_key(app_id, contact_id)
        "contact_presence:#{app_id}:#{contact_id}"
      end

      def last_seen_cache_key(app_id, contact_id)
        "contact_last_seen:#{app_id}:#{contact_id}"
      end

      def active_entries(raw, now)
        return {} unless raw.is_a?(Hash)

        raw.each_with_object({}) do |(k, exp), acc|
          acc[k.to_s] = exp.to_i if exp.to_i > now
        end
      end
    end
  end
end
