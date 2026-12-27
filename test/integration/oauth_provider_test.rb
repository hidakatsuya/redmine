# frozen_string_literal: true

# Redmine - project management software
# Copyright (C) 2006-  Jean-Philippe Lang
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

require_relative '../test_helper'

class OauthProviderTest < Redmine::IntegrationTest
  def setup
    super
    Setting.rest_api_enabled = '1'
  end

  def test_authorize_with_unregistered_redirect_uri_should_render_error
    application = create_application
    log_user('jsmith', 'jsmith')

    get(
      '/oauth/authorize',
      :params => {
        :client_id => application.uid,
        :redirect_uri => 'https://example.com/callback',
        :response_type => 'code',
        :scope => 'view_issues'
      }
    )

    assert_response :bad_request
    assert_select 'h2', :text => I18n.t('doorkeeper.authorizations.error.title')
    assert_select 'p#errorExplanation',
                  :text => I18n.t('doorkeeper.errors.messages.invalid_redirect_uri')
  end

  def test_applications_should_be_denied_for_non_admin_users
    log_user('jsmith', 'jsmith')

    get '/oauth/applications'

    assert_response :forbidden
  end

  def test_api_request_with_revoked_or_expired_token_should_respond_with_401
    token = Doorkeeper::AccessToken.create!(
      :application_id => create_application.id,
      :resource_owner_id => 2,
      :scopes => 'view_issues',
      :expires_in => 7200
    )
    headers = {'Authorization' => "Bearer #{token.plaintext_token}"}

    get '/issues.json', :headers => headers
    assert_response :success

    token.update_columns(:created_at => 3.hours.ago)
    get '/issues.json', :headers => headers
    assert_response :unauthorized

    token.update_columns(:created_at => Time.now, :revoked_at => 1.minute.ago)
    get '/issues.json', :headers => headers
    assert_response :unauthorized
  end

  private

  def create_application
    Doorkeeper::Application.create!(
      :name => 'Test App',
      :redirect_uri => 'http://localhost/callback',
      :scopes => 'view_issues'
    )
  end
end
