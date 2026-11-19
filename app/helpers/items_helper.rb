module ItemsHelper
  def item_glyph(kind)
    case kind
    when "heal" then "flask"
    else "pack"
    end
  end
end
