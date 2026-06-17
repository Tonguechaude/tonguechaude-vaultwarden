# frozen_string_literal: true

require 'spec_helper'

describe 'vaultwarden::url_encode' do
  it { is_expected.to run.with_params('simple').and_return('simple') }
  it { is_expected.to run.with_params('p@ss:word/50%').and_return('p%40ss%3Aword%2F50%25') }
  it { is_expected.to run.with_params('sp ace+plus').and_return('sp%20ace%2Bplus') }
  it { is_expected.to run.with_params(nil).and_raise_error(ArgumentError) }
end
