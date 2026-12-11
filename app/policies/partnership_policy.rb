# frozen_string_literal: true

class PartnershipPolicy < TagPolicy
  def index?
    user.root? || user.partnership_admin?
  end

  def edit?
    user.root? || own_partnership?
  end

  def update?
    edit?
  end

  def permitted_attributes
    return super if user.root?
    return unless user.partnership_admin?

    %i[name slug description partner_ids]
  end

  private

  def own_partnership?
    user.partnerships.include?(record)
  end

  class Scope < Scope
    def resolve
      return Partnership.all if user.root?

      user.partnerships
    end
  end
end
