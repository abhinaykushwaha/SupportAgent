class SavedReplyPolicy < ApplicationPolicy
  def index?
    user&.active?
  end

  def create?
    agent_has_app_access?(record.app_id)
  end

  def destroy?
    agent_has_app_access?(record.app_id)
  end

  class Scope < Scope
    def resolve
      return scope.none if user.nil? || !user.active?
      return scope.all if user.admin?

      scope.where(app_id: user.app_ids)
    end
  end
end
