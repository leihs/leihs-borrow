require "spec_helper"
require_relative "../graphql_helper"

describe "availableQuantityInDateRange with pickupLocationId" do
  let(:user) { FactoryBot.create(:user) }
  let(:pool_a) do
    FactoryBot.create(:inventory_pool,
      enable_alternative_pickup_locations: true,
      transfer_buffer_before_pick_up: 2)
  end
  let(:pool_b) { FactoryBot.create(:inventory_pool) }
  let(:location) { FactoryBot.create(:pickup_location, inventory_pool: pool_a) }
  let(:model) { FactoryBot.create(:leihs_model, transportable: true) }

  before do
    [pool_a, pool_b].each do |pool|
      FactoryBot.create(:direct_access_right, inventory_pool: pool, user: user)
      FactoryBot.create(:item, leihs_model: model, responsible: pool, is_borrowable: true)
    end
    # buffer=2 → a today+8 pickup in pool A needs today+6..+7
    FactoryBot.create(:reservation,
      user: FactoryBot.create(:user),
      inventory_pool: pool_a,
      leihs_model: model,
      status: "approved",
      start_date: Date.today + 5.days,
      end_date: Date.today + 6.days)
  end

  let(:args) do
    "startDate: \"#{Date.today + 8.days}\", " \
    "endDate: \"#{Date.today + 9.days}\", " \
    "pickupLocationId: \"#{location.id}\""
  end

  it "counts only the location's pool in the models connection" do
    q = <<-GRAPHQL
      {
        models(ids: ["#{model.id}"]) {
          edges { node { id availableQuantityInDateRange(#{args}) } }
        }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    expect(result.dig(:data, :models, :edges, 0, :node, :availableQuantityInDateRange)).to eq 0
  end

  it "counts only the location's pool for a single model" do
    q = <<-GRAPHQL
      {
        model(id: "#{model.id}") { id availableQuantityInDateRange(#{args}) }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    expect(result.dig(:data, :model, :availableQuantityInDateRange)).to eq 0
  end

  it "counts both pools without pickupLocationId" do
    q = <<-GRAPHQL
      {
        model(id: "#{model.id}") {
          id
          availableQuantityInDateRange(
            startDate: "#{Date.today + 8.days}",
            endDate: "#{Date.today + 9.days}"
          )
        }
      }
    GRAPHQL
    result = query(q, user.id)
    expect(result[:errors]).to be_nil
    expect(result.dig(:data, :model, :availableQuantityInDateRange)).to eq 2
  end
end
