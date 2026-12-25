class ConversationPolicy < ApplicationPolicy
  def index?
    user&.active?
  end

  def show?
    agent_has_app_access?(record.app_id)
  end

  def update?
    agent_has_app_access?(record.app_id)
  end

  class Scope < Scope
    def resolve
      return scope.none if user.nil? || !user.active?

      scope.where(app_id: user.app_ids)
    end
  end
end
