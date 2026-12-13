require "test_helper"

Capybara.enable_aria_label = true

# Chrome 158 rejects the "*" origin Capybara 3.40.0 clears storage for after
# each test, so every test errors in teardown and the next one starts signed in.
# This is fixed upstream (teamcapybara/capybara#2868) but not yet released;
# drop this once a newer Capybara is out.
if Gem.loaded_specs["capybara"].version == Gem::Version.new("3.40.0")
  require "capybara/selenium/driver"

  Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
    private
      def execute_cdp(cmd, params = {})
        return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

        types = params[:storageTypes].to_s.split(",")
        super("Network.clearBrowserCookies") if types.delete("cookies")

        origin = Capybara.current_session.server&.base_url
        super(cmd, params.merge(origin: origin, storageTypes: types.join(","))) if origin && types.any?
      end
  end)
end

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 430, 932 ]

  private
    def sign_in_as(user)
      visit new_login_code_path
      fill_in "Email", with: user.email
      click_on "Send code"
      assert_text "We sent a one-time"
      fill_in "code", with: user.login_codes.sole.code
      click_on "Verify"
      assert_text "Roll the dice"
    end

    # The result of a roll rises into view only once the die stops, after --roll in game.css.
    def assert_roll_result(selector = ".outcome__verdict", **options)
      assert_selector selector, wait: 4, **options
    end

    def swipe(selector, down:, steps: 8, step_duration: 0.05)
      assert_panels_at_rest
      action = page.driver.browser.action
      action.add_pointer_input(:touch, "finger")
      action.move_to(find(selector).native, device: "finger", duration: 0).pointer_down(device: "finger")
      steps.times { action.move_by(0, down / steps, device: "finger", duration: step_duration) }
      action.pointer_up(device: "finger").perform
      action.release_actions
    end

    def assert_panels_at_rest
      page.document.synchronize do
        sliding = evaluate_script("document.getAnimations().some(animation => !(animation instanceof CSSAnimation))")
        raise Capybara::ExpectationNotMet, "A panel is still sliding" if sliding
      end
    end

    def tab_to(selector, **options)
      assert_selector selector, visible: :all, **options
      press :tab
      first_stop = page.active_element

      until has_selector?("#{selector}:focus", visible: :all, wait: 0, **options)
        press :tab
        flunk "Tabbed past #{selector}" if page.active_element == first_stop
      end
    end

    def press(key)
      page.driver.browser.action.send_keys(key).perform
    end
end
