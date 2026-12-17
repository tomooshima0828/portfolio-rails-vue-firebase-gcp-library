class Tag < ApplicationRecord
  # 代入したときだけでなく、find_by(name: ...) で探すときにも同じ変換をかける
  normalizes :name, with: ->(name) { name.strip.downcase }

  validates :name, presence: true, length: { maximum: 20 }, uniqueness: true
end
