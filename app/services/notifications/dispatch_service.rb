module Notifications
  class DispatchService
    def self.notify_conversation!(conversation:, kind:, title:, body: nil)
      new.notify_conversation!(conversation: conversation, kind: kind, title: title, body: body)
    end

    def notify_conversation!(conversation:, kind:, title:, body: nil)
      app = conversation.app
      return unless app.feature_enabled?(:urgent_handoff_alerts_enabled) || kind != "handoff"

      recipients = Agent.where(app_id: app.id, active: true)

      recipients.find_each do |agent|
        next unless agent.feature_enabled?(:notifications_enabled)

        AgentNotification.create!(
          app_id: app.id,
          agent: agent,
          conversation: conversation,
          kind: kind,
          title: title.to_s.truncate(160),
          body: body.to_s.presence&.truncate(240)
        )
      end
    end
  end
end
