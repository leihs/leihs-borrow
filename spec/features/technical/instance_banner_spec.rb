require "spec_helper"
require_relative "../shared/common"

feature "Instance banner" do
  before :each do
    @user = FactoryBot.create(:user)
  end

  def set_banner(text)
    database[:system_and_security_settings].update(instance_banner_text: text)
  end

  scenario "no banner when the text is not set" do
    log_in_as_user_with_email(@user.email)
    expect(page).to have_css "#app"
    expect(page).not_to have_css "#leihs-instance-banner"
  end

  scenario "banner and noindex on borrow pages" do
    set_banner "STAGING"
    log_in_as_user_with_email(@user.email)

    ["/borrow/", "/borrow/rentals/", "/borrow/does-not-exist"].each do |path|
      visit path
      expect(page).to have_css "#leihs-instance-banner", text: "STAGING"
      expect(page).to have_css "meta[name='robots'][content='noindex,nofollow']",
        visible: false
    end
  end

  scenario "banner does not cover the navigation" do
    set_banner "STAGING"
    page.driver.browser.manage.window.resize_to(450, 750)
    log_in_as_user_with_email(@user.email)
    visit "/borrow/"
    expect(page).to have_css ".page-layout__content h1"

    expect(rect("#leihs-instance-banner")["height"]).to be > 0
    expect(rect(".page-layout__top-row")["top"])
      .to be >= rect("#leihs-instance-banner")["bottom"]

    find("nav .ui-menu-icon").click
    expect(page).to have_css ".page-layout__nav-overlay"
    expect(rect(".page-layout__nav-overlay")["top"])
      .to be >= rect("nav.topnav")["bottom"]
    find("nav .ui-menu-icon").click
    expect(page).not_to have_css ".page-layout__nav-overlay"

    page.execute_script(<<~JS)
      document.querySelector(".page-layout__content").style.minHeight = "3000px";
      window.scrollTo({ top: 500, behavior: "instant" });
    JS
    expect(rect("#leihs-instance-banner")["bottom"]).to be < 0
    expect(rect(".page-layout__top-row")["top"]).to eq 0
  end

  def rect(selector)
    page.evaluate_script(
      "document.querySelector(#{selector.to_json}).getBoundingClientRect().toJSON()"
    )
  end
end
