# frozen_string_literal: true

require 'spec_helper'

# vaultwarden::web_vault is private, so it is tested through the public class
describe 'vaultwarden' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      it { is_expected.to contain_class('vaultwarden::web_vault') }

      it do
        is_expected.to contain_archive('/var/lib/vaultwarden/bw_web_v2026.4.1.tar.gz').with(
          'source'       => 'https://github.com/dani-garcia/bw_web_builds/releases/download/v2026.4.1/bw_web_v2026.4.1.tar.gz',
          'extract_path' => '/var/lib/vaultwarden',
          'creates'      => '/var/lib/vaultwarden/web-vault',
        )
      end

      it do
        is_expected.to contain_file('/var/lib/vaultwarden/web-vault').with(
          'ensure' => 'directory',
          'owner'  => 'vaultwarden',
          'group'  => 'vaultwarden',
        )
      end

      context 'with web_vault => false' do
        let(:params) { { web_vault: false } }

        it { is_expected.not_to contain_class('vaultwarden::web_vault') }
        it { is_expected.to compile.with_all_deps }
      end
    end
  end
end
