require "spec_helper"
require_relative "../graphql_helper"

describe "option cover image of a reservation" do
  let(:user) { FactoryBot.create(:user) }
  let(:inventory_pool) { FactoryBot.create(:inventory_pool) }
  let(:contract) do
    Contract.create_with_disabled_triggers(
      SecureRandom.uuid, user.id, inventory_pool.id, "open"
    )
  end

  let(:q) do
    <<-GRAPHQL
      {
        reservations(metaState: CURRENT_LENDING) {
          option {
            id
            coverImage {
              id
              imageUrl
            }
          }
        }
      }
    GRAPHQL
  end

  before(:example) do
    FactoryBot.create(:direct_access_right,
      inventory_pool: inventory_pool,
      user: user)
  end

  def create_option_reservation(option)
    FactoryBot.create(:reservation,
      user: user,
      inventory_pool: inventory_pool,
      contract: contract,
      status: "signed",
      leihs_model: nil,
      option: option)
  end

  it "is returned when the option has one" do
    option = FactoryBot.create(:option, inventory_pool: inventory_pool)
    image = FactoryBot.create(:image, :for_option, target_id: option.id)
    option.update(cover_image_id: image.id)
    create_option_reservation(option)

    result = query(q, user.id)
    expect_graphql_result(
      result,
      {reservations: [
        {option: {id: option.id,
                  coverImage: {id: image.id,
                               imageUrl: "/borrow/images/#{image.id}"}}}
      ]}
    )
  end

  it "is null when the option has none" do
    option = FactoryBot.create(:option, inventory_pool: inventory_pool)
    create_option_reservation(option)

    result = query(q, user.id)
    expect_graphql_result(
      result,
      {reservations: [{option: {id: option.id, coverImage: nil}}]}
    )
  end
end
