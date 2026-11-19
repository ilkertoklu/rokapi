module ScenesHelper
  def watch_status(scene)
    name = scene.active_player.name

    case
    when scene.choosing? then t("scenes.watch.deciding", name: name)
    when scene.rolling? then t("scenes.watch.rolling", name: name)
    else t("scenes.watch.reading", name: name)
    end
  end

  def stakes_lines(choice)
    outcomes = {
      success: (t(choice.reward_kind, scope: "choice.rewards", name: choice.reward_name) if choice.reward_kind.present? && choice.reward_kind != "none"),
      failure: (t(choice.risk_kind, scope: "choice.risks", name: choice.risk_name) if choice.risk_kind.present? && choice.risk_kind != "health")
    }.compact

    outcomes.map { |side, outcome| t(side, scope: "choice.stakes", outcome:) }
  end
end
