require "spec_helper"
require_relative "graphql_helper"

describe "reservations" do
  let(:user) do
    FactoryBot.create(
      :user,
      id: "890c7116-7649-4620-aa60-ff3a814c6ca9"
    )
  end

  let(:inventory_pool_1) do
    FactoryBot.create(
      :inventory_pool,
      id: "93c17c42-50d6-4af9-aa3b-96a0aafb8011"
    )
  end

  let(:inventory_pool_2) do
    FactoryBot.create(
      :inventory_pool,
      id: "5271c14b-e6ef-4252-8d2a-cb0af9ed5a1f"
    )
  end

  let(:model_1) do
    FactoryBot.create(:leihs_model,
      id: "906ac7a7-1f1e-4367-b1f0-fa63052fbd0f")
  end

  let(:model_2) do
    FactoryBot.create(:leihs_model,
      id: "0a0feaf8-9537-4d39-b5f2-b9411778c90c")
  end

  let(:model_3) do
    FactoryBot.create(:leihs_model,
      id: "b5925821-6835-4b77-bd16-2ae280113eb6")
  end

  before(:example) do
    FactoryBot.create(:direct_access_right,
      inventory_pool: inventory_pool_1,
      user: user)
    FactoryBot.create(:direct_access_right,
      inventory_pool: inventory_pool_2,
      user: user)
  end

  context "create" do
    let(:q) do
      <<-GRAPHQL
        mutation(
          $modelId: UUID!,
          $startDate: Date!,
          $endDate: Date!,
          $quantity: Int!,
          $inventoryPoolIds: [UUID!],
          $userId: UUID!
        ) {
          createReservation(
            modelId: $modelId,
            startDate: $startDate,
            endDate: $endDate,
            quantity: $quantity,
            inventoryPoolIds: $inventoryPoolIds,
            userId: $userId
          ) {
            id
            createdAt
            updatedAt
          }
        }
      GRAPHQL
    end

    context "within one pool" do
      it "with explicit inventory pool ids" do
        model_1.add_item(
          FactoryBot.create(:item,
            is_borrowable: true,
            responsible: inventory_pool_1)
        )

        vars = {
          modelId: model_1.id,
          startDate: Date.tomorrow.strftime,
          endDate: (Date.tomorrow + 1.day).strftime,
          quantity: 1,
          inventoryPoolIds: [inventory_pool_1.id],
          userId: user.id
        }

        result = query(q, user.id, vars).deep_symbolize_keys

        reservations = result.dig(:data, :createReservation)
        expect(reservations.count).to eq 1
      end

      it "stores UTC timestamps regardless of settings time zone" do
        database[:settings].update(time_zone: "Europe/Zurich")
        model_1.add_item(
          FactoryBot.create(:item,
            is_borrowable: true,
            responsible: inventory_pool_1)
        )

        vars = {
          modelId: model_1.id,
          startDate: Date.tomorrow.strftime,
          endDate: (Date.tomorrow + 1.day).strftime,
          quantity: 1,
          inventoryPoolIds: [inventory_pool_1.id],
          userId: user.id
        }

        result = query(q, user.id, vars).deep_symbolize_keys
        id = result.dig(:data, :createReservation).first[:id]

        diffs = database.fetch(<<~SQL, id).first
          SELECT
            abs(extract(epoch FROM created_at - (now() AT TIME ZONE 'UTC'))) AS created,
            abs(extract(epoch FROM updated_at - (now() AT TIME ZONE 'UTC'))) AS updated
          FROM reservations WHERE id = ?
        SQL
        expect(diffs[:created]).to be < 60
        expect(diffs[:updated]).to be < 60
      end

      context "throws error" do
        it "model not reservable" do
          vars = {
            modelId: model_1.id,
            startDate: Date.tomorrow.strftime,
            endDate: (Date.tomorrow + 1.day).strftime,
            quantity: 1,
            userId: user.id
          }

          result = query(q, user.id, vars).deep_symbolize_keys
          expect(result[:data][:createReservation]).to be_nil
          expect(result[:errors].first[:message]).to eq \
            "Model either does not exist or is not reservable by the user."
        end

        it "quantity not available" do
          2.times do
            model_1.add_item(
              FactoryBot.create(:item,
                is_borrowable: true,
                responsible: inventory_pool_1)
            )
          end

          vars = {
            modelId: model_1.id,
            startDate: Date.tomorrow.strftime,
            endDate: (Date.tomorrow + 1.day).strftime,
            quantity: 3,
            inventoryPoolIds: [inventory_pool_1.id],
            userId: user.id
          }

          result = query(q, user.id, vars).deep_symbolize_keys
          expect(result[:data][:createReservation]).to be_nil
          expect(result[:errors].first[:message]).to eq \
            "Desired quantity is not available anymore."
        end
      end
    end

    context "max visits" do
      let(:vars) do
        {modelId: model_1.id,
         startDate: Date.tomorrow.strftime,
         endDate: Date.tomorrow.strftime,
         quantity: 1,
         inventoryPoolIds: [inventory_pool_1.id],
         userId: user.id}
      end

      before(:example) do
        3.times do
          model_1.add_item(
            FactoryBot.create(:item,
              is_borrowable: true,
              responsible: inventory_pool_1)
          )
        end
        Workday.find(inventory_pool_id: inventory_pool_1.id)
          .update(max_visits: (0..6).to_h { |d| [d.to_s, "2"] })

        customer_order = FactoryBot.create(:order, user: user)
        pool_order = FactoryBot.create(:pool_order,
          user: user,
          inventory_pool: inventory_pool_1,
          state: :submitted,
          order: customer_order)
        FactoryBot.create(:reservation,
          status: :submitted,
          order: pool_order,
          leihs_model: model_1,
          inventory_pool: inventory_pool_1,
          start_date: Date.tomorrow,
          end_date: Date.tomorrow,
          user: user)
      end

      def create_approved_reservation(for_user)
        FactoryBot.create(:reservation,
          status: :approved,
          leihs_model: model_1,
          inventory_pool: inventory_pool_1,
          start_date: Date.tomorrow,
          end_date: Date.tomorrow,
          user: for_user)
      end

      it "counts submitted and approved of same user as one visit" do
        create_approved_reservation(user)

        result = query(q, user.id, vars).deep_symbolize_keys
        expect(result[:errors]).to be_nil
        expect(result.dig(:data, :createReservation).count).to eq 1
      end

      it "throws error if capacity reached by other users" do
        create_approved_reservation(FactoryBot.create(:user))

        result = query(q, user.id, vars).deep_symbolize_keys
        expect(result[:data][:createReservation]).to be_nil
        expect(result[:errors].first[:message]).to eq \
          "Not allowed to create reservation in this pool."
      end
    end
  end

  it "delete" do
    delegation = FactoryBot.create(:delegation)
    delegation.add_delegation_user(user)

    r1 = FactoryBot.create(:reservation, user: user)
    r2 = FactoryBot.create(:reservation, user: delegation)
    r3 = FactoryBot.create(:reservation)

    q = <<-GRAPHQL
      mutation($ids: [UUID!]) {
        deleteReservationLines(
          ids: $ids
        )
      }
    GRAPHQL

    vars = {ids: [r1.id, r2.id, r3.id]}

    result = query(q, user.id, vars).deep_symbolize_keys
    expect(result[:data][:deleteReservationLines].to_set).to eq(Set[r1.id, r2.id])
    expect(result[:errors]).to be_nil
  end

  context "current lending" do
    it "excludes reservations dropped off at a pickup location" do
      open_contract = Contract.create_with_disabled_triggers(
        "5c2a1e0a-6e29-4c1a-8e0a-1a4c1e0a6e29",
        user.id,
        inventory_pool_1.id,
        :open
      )

      still_current = FactoryBot.create(:reservation,
        user: user,
        inventory_pool: inventory_pool_1,
        contract: open_contract,
        leihs_model: model_1,
        status: "signed",
        start_date: Date.today - 2.days,
        end_date: Date.tomorrow)

      FactoryBot.create(:reservation,
        user: user,
        inventory_pool: inventory_pool_1,
        contract: open_contract,
        leihs_model: model_2,
        status: "signed",
        start_date: Date.today - 2.days,
        end_date: Date.yesterday,
        sent_back_to_main_location_at: DateTime.now)

      q = <<-GRAPHQL
        query($userId: UUID!) {
          reservations(userId: $userId, metaState: CURRENT_LENDING) {
            id
          }
        }
      GRAPHQL

      vars = {userId: user.id}
      result = query(q, user.id, vars).deep_symbolize_keys
      ids = result.dig(:data, :reservations).map { |r| r[:id] }

      expect(ids).to eq [still_current.id]
    end
  end
end
