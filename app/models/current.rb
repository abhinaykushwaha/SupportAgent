class Current < ActiveSupport::CurrentAttributes
  attribute :agent_session, :agent, :widget_session, :contact, :app
end
