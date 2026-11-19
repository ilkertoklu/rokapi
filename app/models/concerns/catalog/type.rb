class Catalog::Type < ActiveModel::Type::Value
  def initialize(catalog)
    @catalog = catalog
    super()
  end

  def cast(value)
    value.is_a?(@catalog) ? value : @catalog[value.to_s]
  end

  def serialize(value)
    value.respond_to?(:key) ? value.key : value
  end
end
