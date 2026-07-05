# frozen_string_literal: true

require 'spec_helper'

describe 'vaultwarden::env_escape' do
  it { is_expected.to run.with_params('simple').and_return('"simple"') }
  it { is_expected.to run.with_params('back\\slash').and_return('"back\\\\slash"') }
  it { is_expected.to run.with_params('quo"te').and_return('"quo\\"te"') }
  it { is_expected.to run.with_params(' padded ').and_return('" padded "') }
  it { is_expected.to run.with_params('$argon2id$v=19$m=65540').and_return('"$argon2id$v=19$m=65540"') }
end
