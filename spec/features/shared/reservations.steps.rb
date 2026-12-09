def create_reservations_from_table_for_user(user, table)
  expect(user).to be_a User
  table.hashes.each do |r|
    model = LeihsModel.find(product: r["model"]).presence || fail("Model not found: #{r["model"].inspect}")
    pool = InventoryPool.find(name: r["pool"]).presence || fail("Pool not found: #{r["pool"].inspect}")
    start_date = r["start-date"] ? Date.parse(r["start-date"]) : custom_eval(r["relative-start-date"]).to_date
    end_date = r["end-date"] ? Date.parse(r["end-date"]) : custom_eval(r["relative-end-date"]).to_date
    expect(start_date).to be_a Date
    expect(end_date).to be_a Date
    pickup_location = if r["pickup-location"].presence
      PickupLocation.find(name: r["pickup-location"], inventory_pool_id: pool.id).presence ||
        fail("Pickup location not found in pool #{pool.name.inspect}: #{r["pickup-location"].inspect}")
    end
    FactoryBot.create(
      :reservation,
      user: user,
      quantity: r["quantity"].to_i,
      start_date: start_date,
      end_date: end_date,
      leihs_model: model,
      inventory_pool: pool,
      pickup_location_id: pickup_location.try(:id),
      # Anything but "unsubmitted" makes the reservation block availability for
      # everybody else instead of sitting in this user's cart.
      status: r["status"].presence || "unsubmitted"
    )
  end
end

step "the following reservations exist for the user:" do |table|
  expect(@user).to be_a User
  create_reservations_from_table_for_user(@user, table)
end

step "the following reservations exist for the user :username:" do |username, table|
  user = User.find(login: username) || User.find(login: user_login_from_full_name(username))
  create_reservations_from_table_for_user(user, table)
end
