require "application_system_test_case"

class SoloSetupTest < ApplicationSystemTestCase
  test "logging in and spending the character's free points" do
    visit new_login_code_path
    fill_in "Email", with: users(:sevval).email
    click_on "Send code"
    assert_text "We sent a one-time"

    fill_in "code", with: LoginCode.last.code
    click_on "Verify"
    assert_text "Roll the dice"

    click_on "Start a new adventure"
    click_on "Solo"
    click_on "Draw again"
    assert_no_selector "html[aria-busy]"
    execute_script "document.querySelector('.hand').scrollTo({ left: 10000 })"
    assert_selector ".fate-card--face-down:has(:checked)", text: "Surprise"
    assert_selector ".hand__dot--face-down.hand__dot--current"
    click_on "Create your character"

    choose "Mage", allow_label_click: true
    assert_field "character[stats][intelligence]", with: "15"
    assert_button "I'm ready · 6 points left", disabled: true
    assert_button "Lower", disabled: true, count: 6

    3.times { click_on "Raise Intelligence" }
    assert_button "Raise Intelligence", disabled: true
    assert_button "Lower Intelligence", disabled: false

    3.times { click_on "Raise Wisdom" }
    assert_field "character[stats][intelligence]", with: "18"
    assert_field "character[stats][wisdom]", with: "17"
    assert_button "Raise", disabled: true, count: 6

    click_on "I'm ready"
    assert_text "The narrator is getting ready"

    character = users(:sevval).game_sessions.sole.player_for(users(:sevval)).character
    assert character.game_session.surprise?
    assert_equal "mage", character.klass
    assert_equal 18, character.stats["intelligence"]
  end

  test "drawing again shows the new first card as chosen" do
    sign_in_as users(:sevval)
    click_on "Start a new adventure"
    click_on "Solo"
    assert_link "Draw again"
    execute_script "document.querySelector('.hand').scrollTo({ left: 10000 })"
    assert_selector ".hand__dot--face-down.hand__dot--current"

    click_on "Draw again"
    assert_selector ".fate-card:first-child:has(:checked)", obscured: false
    assert_selector ".hand__dot:first-child.hand__dot--current"
    assert_selector ".hand__dot--current", count: 1

    execute_script "document.querySelector('.hand').scrollTo({ left: 10000 })"
    assert_selector ".hand__dot--face-down.hand__dot--current"
  end

  test "playing in Turkish from the welcome screen on" do
    visit welcome_path
    click_on "Türkçe"
    assert_link "E-posta ile hesap oluştur"

    click_on "Giriş yap"
    fill_in "E-posta", with: users(:sevval).email
    click_on "Kod gönder"
    assert_button "Doğrula · 6 hane kaldı", disabled: true

    fill_in "code", with: LoginCode.last.code
    click_on "Doğrula"
    assert_text "Zarları at"

    click_on "Yeni macera kur"
    click_on "Tek kişilik"
    click_on "Karakterini oluştur"

    choose "Büyücü", allow_label_click: true
    assert_button "Hazırım · 6 puan kaldı", disabled: true

    3.times { click_on "Zekâ değerini yükselt" }
    3.times { click_on "Sezgi değerini yükselt" }
    click_on "Hazırım"
    assert_text "Anlatıcı hazırlanıyor"

    game_session = users(:sevval).game_sessions.sole
    assert_equal "tr", game_session.locale
    assert_equal "mage", game_session.players.sole.character.klass
    assert_match "büyücü", game_session.players.sole.character.identity
  end
end
