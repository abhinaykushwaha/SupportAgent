module Retention
  class PurgeJob < ApplicationJob
    queue_as :default

    def perform(retention_months: ENV.fetch("RETENTION_MONTHS", "12").to_i)
      cutoff = retention_months.months.ago
      purged_count = 0

      Conversation.where(status: "resolved")
                  .where("resolved_at IS NOT NULL AND resolved_at < ?", cutoff)
                  .find_each do |conv|
        ActiveRecord::Base.transaction do
          conv.messages.find_each { |msg| msg.attachments.purge }
          conv.destroy!
          purged_count += 1
        end
      end

      if purged_count.positive?
        AuditLog.create!(
          actor_type: "System",
          action: "retention.purged",
          metadata: { purged_conversations: purged_count, cutoff: cutoff.iso8601 },
          created_at: Time.current
        )
      end

      purged_count
    end
  end
end
