class PromotionalCampaignPolicy < ApplicationPolicy
  def index?
    user&.active? && user.admin?
  end

  def show?
    user&.active? && user.admin? && agent_has_app_access?(record.app_id)
  end

  def create?
    user&.active? && user.admin? && agent_has_app_access?(record.app_id)
  end

  def update?
    show?
  end

  def destroy?
    show?
  end

  class Scope < Scope
    def resolve
      return scope.none unless user&.active? && user.admin?

      scope.where(app_id: user.app_ids)
    end
  end
end
