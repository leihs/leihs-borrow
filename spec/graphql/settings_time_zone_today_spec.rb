require "spec_helper"
require_relative "graphql_helper"

# "Today" must come from settings.time_zone, not from the server's time zone.
# One of the two zones (26 h apart) always has a different date than the
# server.
describe "today in the settings time zone" do
  let(:zone) do
    ["Pacific/Kiritimati", "Etc/GMT+12"]
      .find { |z| Time.now.in_time_zone(z).to_date != Date.today }
  end
  let(:zone_today) { Time.now.in_time_zone(zone).to_date }

  let(:user) { FactoryBot.create(:user) }
  let(:inventory_pool) { FactoryBot.create(:inventory_pool) }
  let(:model) { FactoryBot.create(:leihs_model) }

  before do
    FactoryBot.create(:direct_access_right, inventory_pool: inventory_pool, user: user)
    FactoryBot.create(:item, leihs_model: model, responsible: inventory_pool, is_borrowable: true)
    database[:settings].update(time_zone: zone)
  end

  it "earliest possible pickup date is today" do
    q = <<-GRAPHQL
      {
        inventoryPool(id: "#{inventory_pool.id}") {
          availability(startDate: "#{zone_today}", endDate: "#{zone_today + 7.days}") {
            earliestPossiblePickupDate
          }
        }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    date = result.dig(:data, :inventoryPool, :availability, :earliestPossiblePickupDate)
    expect(Date.parse(date)).to eq zone_today
  end

  def available_quantity(start_date)
    q = <<-GRAPHQL
      {
        model(id: "#{model.id}") {
          availableQuantityInDateRange(
            startDate: "#{start_date}",
            endDate: "#{start_date + 1.day}"
          )
        }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    result.dig(:data, :model, :availableQuantityInDateRange)
  end

  it "available quantity starting today" do
    expect(available_quantity(zone_today)).to eq 1
  end

  it "no available quantity starting yesterday" do
    expect(available_quantity(zone_today - 1.day)).to eq 0
  end

  def refined_rental_state(end_date)
    order = FactoryBot.create(:order, user: user)
    pool_order = FactoryBot.create(:pool_order,
      order: order,
      user: user,
      inventory_pool: inventory_pool,
      state: "approved")
    FactoryBot.create(:reservation,
      user: user,
      inventory_pool: inventory_pool,
      order: pool_order,
      status: "approved",
      start_date: end_date - 1.day,
      end_date: end_date,
      leihs_model: model)
    q = <<-GRAPHQL
      {
        rental(id: "#{order.id}") { refinedRentalState }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    result.dig(:data, :rental, :refinedRentalState)
  end

  it "approved reservation ending yesterday is expired" do
    expect(refined_rental_state(zone_today - 1.day)).to include "EXPIRED"
  end

  it "approved reservation ending today is not expired" do
    expect(refined_rental_state(zone_today)).not_to include "EXPIRED"
  end

  def suspension_count(suspended_until)
    FactoryBot.create(:suspension,
      user: user,
      inventory_pool: inventory_pool,
      suspended_until: suspended_until)
    q = <<-GRAPHQL
      {
        currentUser { user { suspensions { id } } }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    result.dig(:data, :currentUser, :user, :suspensions).count
  end

  it "suspension ending yesterday is not active" do
    expect(suspension_count(zone_today - 1.day)).to eq 0
  end

  it "suspension ending today is active" do
    expect(suspension_count(zone_today)).to eq 1
  end

  def holiday_count(end_date)
    FactoryBot.create(:holiday,
      inventory_pool: inventory_pool,
      start_date: end_date - 1.day,
      end_date: end_date)
    q = <<-GRAPHQL
      {
        inventoryPool(id: "#{inventory_pool.id}") { holidays { name } }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    result.dig(:data, :inventoryPool, :holidays).count
  end

  it "holiday ending yesterday is not listed" do
    expect(holiday_count(zone_today - 1.day)).to eq 0
  end

  it "holiday ending today is listed" do
    expect(holiday_count(zone_today)).to eq 1
  end
end
