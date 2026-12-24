class AgentInvitePolicy < ApplicationPolicy
  def index?
    user&.active? && user.admin?
  end

  def create?
    user&.active? && user.admin?
  end

  class Scope < Scope
    def resolve
      return scope.none unless user&.active? && user.admin?

      scope.all
    end
  end
end
