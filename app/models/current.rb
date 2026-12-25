class Current < ActiveSupport::CurrentAttributes
  attribute :agent_session, :agent, :platform_admin_session, :platform_admin, :widget_session, :contact, :app
end
