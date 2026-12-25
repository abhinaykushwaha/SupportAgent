class AppPolicy < ApplicationPolicy
  def index?
    user&.active?
  end

  def show?
    agent_has_app_access?(record.id)
  end

  def update?
    user&.active? && user.admin? && agent_has_app_access?(record.id)
  end

  class Scope < Scope
    def resolve
      return scope.none if user.nil? || !user.active?

      scope.where(id: user.app_ids)
    end
  end
end
