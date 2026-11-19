class GameSessions::AcknowledgementsController < ApplicationController
  include GameSessionScoped

  def create
    @player.rolls.order(:id).last&.acknowledge

    respond_to do |format|
      format.html { redirect_to_game_session }
      format.json { head :no_content }
    end
  end
end
