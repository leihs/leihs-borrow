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
end
