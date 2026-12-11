# frozen_string_literal: true

# app/policies/neighbourhood_policy.rb
class NeighbourhoodPolicy < ApplicationPolicy
  def index?
    user.root? or user.neighbourhood_admin?
  end

  # The cascading neighbourhood picker (children/hierarchy JSON endpoints) is
  # embedded in the partner, site and user forms, so every admin role that can
  # reach those forms needs access — not just neighbourhood admins. A
  # partnership admin without neighbourhoods of their own can still edit
  # partners in their partnership(s) and must be able to pick service areas.
  def cascade?
    user.root? || user.neighbourhood_admin? || user.partner_admin? ||
      user.partnership_admin? || user.site_admin?
  end

  def new?
    user.root?
  end

  def create?
    user.root?
  end

  def show?
    user.root? || user.neighbourhood_admin?
  end

  def edit?
    user.root?
  end

  def update?
    user.root?
  end

  def destroy?
    user.root?
  end

  def set_users?
    user.root?
  end

  def permitted_attributes
    %i[name name_abbr unit unit_code_key unit_code_value unit_name release_date].push(user_ids: []) if user.root?
  end

  class Scope < Scope
    def resolve
      if user.root?
        scope.all
      elsif user.neighbourhood_admin?
        scope.where(id: user.owned_neighbourhood_ids).distinct
      else
        scope.none
      end
    end
  end
end
