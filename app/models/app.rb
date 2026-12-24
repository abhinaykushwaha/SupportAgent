class App < ApplicationRecord
  has_many :app_memberships, dependent: :destroy
  has_many :agents, through: :app_memberships
  has_many :contacts, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :messages, dependent: :destroy
  has_many :tags, dependent: :destroy
  has_many :saved_replies, dependent: :destroy
  has_many :data_tools, dependent: :destroy
  has_many :articles, dependent: :destroy
  has_many :chunks, dependent: :destroy
  has_many :audit_logs, dependent: :nullify

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9\-_]+\z/ }
end
