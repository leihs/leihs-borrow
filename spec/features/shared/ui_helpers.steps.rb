step "I see the page title :title" do |title|
  wait_until {
    @page = get_ui_page_headings
    @page[:title] === title
  }
end

step "the page subtitle is :subtitle" do |subtitle|
  wait_until {
    @page = get_ui_page_headings
    @page[:subtitle] === subtitle
  }
end

step "the calendar has finished loading" do
  wait_until { page.has_no_selector? ".rdrMonthPassiveOverlay" }
end

step "I see the :name section" do |section_name|
  @section = find_ui_section(title: section_name)
  expect(@section).to be
end

step "I see the following text in the :name section:" do |section_name, txt|
  section = find_ui_section(title: section_name)
  expect(section).to be
  within(section) do
    section_text = first("div")
    expect(section_text.text).to eq txt
  end
end

step "I see the :title dialog" do |title|
  @dialog = find_ui_modal_dialog(title: title)
  expect(@dialog).to be
end

step "the :title dialog has closed" do |title|
  expect(find_ui_modal_dialog(title: title, present: false)).to be
end

step "I accept the :title dialog" do |title|
  within(find_ui_modal_dialog(title: title)) do
    find("button.btn-primary").click
  end
end

step "I accept the :title dialog with the text:" do |title, text|
  within(find_ui_modal_dialog(title: title)) do
    expect(find(".modal-body").text).to eq interpolate_dates_short(text)
    find("button.btn-primary").click
  end
end

def card_data_matches_table?(card_data, table)
  actual_data = card_data.map { |l| l.slice(*table.headers.map(&:to_sym)) }
  expected_lines = table.hashes.map { |h| h.transform_values { |v| custom_interpolation(v) } }
  actual_data == symbolize_hash_keys(expected_lines)
end

def expect_equal_card_data(card_data, table)
  # ignore keys that are not present in the expectations table by removing them:
  actual_data = card_data.map { |l| l.slice(*table.headers.map(&:to_sym)) }

  # apply interpolation
  expected_lines = table.hashes.map { |h| h.transform_values { |v| custom_interpolation(v) } }

  expect(actual_data).to eq symbolize_hash_keys(expected_lines)
end

def wait_for_card_data_matching
  wait_until do
    yield
  rescue Capybara::ElementNotFound, Selenium::WebDriver::Error::StaleElementReferenceError
    false
  end
end

step "I see the following lines in the :name section:" do |section_name, table|
  wait_for_card_data_matching do
    items_section = find_ui_section(title: section_name)
    card_data_matches_table?(get_ui_list_cards(items_section), table)
  end
  items_section = find_ui_section(title: section_name)
  expect_equal_card_data(get_ui_list_cards(items_section), table)
end

step "I see the following lines in the page content:" do |table|
  # Wait until list cards match — needed after profile switch reload / GraphQL refetch
  # where a single snapshot can still see the previous profile or an empty loading state.
  wait_for_card_data_matching do
    card_data_matches_table?(get_ui_list_cards(find_ui_page_content), table)
  end
  expect_equal_card_data(get_ui_list_cards(find_ui_page_content), table)
end

step "I click on the card with title :title" do |title|
  card = get_ui_list_card_by_title(title)
  expect(card).to be
  card.click
end

step "I click on the card with body containing :text" do |text|
  card = find_ui_list_cards.find do |c|
    c.first(":scope [data-test-id=body]")&.text&.include?(text)
  end
  expect(card).to be
  card.click
end

step "I resize the window to mobile size" do
  page.driver.browser.manage.window.resize_to(450, 750)
end

step "I click on the burger menu" do
  find("nav .ui-menu-icon").click
end

step "I see no warnings in the :title section" do |section_name|
  section = find_ui_section(title: section_name)
  expect(section).to be
  within(section) { expect(page).to have_no_css ".invalid-feedback" }
end

# Selects are labelled through a visually hidden <label for=...>, so the label text
# is the stable handle while the id is what Capybara needs.
def select_for_label(label)
  find("select[id='#{find("label", text: label, match: :first)[:for]}']")
end

step "the :label select offers these options:" do |label, table|
  expect(select_for_label(label).all("option").map(&:text)).to eq table.rows.flatten
end

step "the :label select shows :option" do |label, option|
  select_box = select_for_label(label)
  expect(select_box.find("option[value='#{select_box.value}']").text).to eq option
end
