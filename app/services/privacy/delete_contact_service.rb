module Privacy
  class DeleteContactService
    def call(app_id:, contact_id:, actor_agent: nil)
      contact = Contact.for_app(app_id).find(contact_id)

      ActiveRecord::Base.transaction do
        contact.conversations.find_each do |conv|
          conv.messages.find_each { |msg| msg.attachments.purge }
        end
        WidgetSession.for_app(app_id).where(contact_id: contact.id).delete_all
        contact.destroy!

        AuditLog.create!(
          app_id: app_id,
          actor_type: actor_agent ? "Agent" : "System",
          actor_id: actor_agent&.id,
          action: "privacy.contact_deleted",
          target_type: "Contact",
          target_id: contact_id,
          created_at: Time.current
        )
      end

      true
    end
  end
end
