class AppPolicy < ApplicationPolicy
  def index?
    user&.active?
  end

  def show?
    agent_has_app_access?(record.id)
  end

  def create?
    user&.active? && user.admin?
  end

  def update?
    user&.active? && user.admin?
  end

  def destroy?
    user&.active? && user.admin?
  end

  class Scope < Scope
    def resolve
      return scope.none if user.nil? || !user.active?
      return scope.all if user.admin?

      scope.where(id: user.app_ids)
    end
  end
end
