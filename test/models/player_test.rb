require "test_helper"

class PlayerTest < ActiveSupport::TestCase
  test "the host is the player who opened the room" do
    assert players(:ilker_room_host).host?
    assert_not players(:deniz_room_guest).host?
  end

  test "a hero stands while they have health and a player" do
    player = players(:ilker_solo_host)
    assert player.standing?

    player.character.update! hp: 0
    assert player.fallen?
    assert_not player.standing?
  end

  test "leaving a started game keeps the seat, leaving a lobby gives it up" do
    guest = players(:deniz_room_guest)
    guest.depart
    assert_not Player.exists?(guest.id)

    host = players(:deniz_solo_host)
    host.depart
    assert host.reload.departed?
    assert_not host.standing?
  end
end
