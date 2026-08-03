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

      it 'points WEB_VAULT_FOLDER at the stable directory' do
        is_expected.to contain_file('/etc/vaultwarden/vaultwarden.env')
          .with_content(%r{^WEB_VAULT_FOLDER=/var/lib/vaultwarden/web-vault$})
      end

      it 'wipes the directory before re-extracting when the marker version does not match' do
        is_expected.to contain_exec('remove stale web-vault').with(
          'command' => 'rm -rf /var/lib/vaultwarden/web-vault',
          'onlyif'  => '/usr/bin/test "$(cat /var/lib/vaultwarden/web-vault/.puppet_wv_version 2>/dev/null)" != "v2026.4.1"',
        ).that_comes_before('Archive[/var/lib/vaultwarden/bw_web_v2026.4.1.tar.gz]')
      end

      it 'records the extracted version and restarts the service when it changes' do
        is_expected.to contain_file('/var/lib/vaultwarden/web-vault/.puppet_wv_version').with(
          'content' => 'v2026.4.1',
        ).that_notifies('Class[vaultwarden::service]')
      end

      context 'with wv_version => v2026.5.0 (upgrade)' do
        let(:params) { { wv_version: 'v2026.5.0' } }

        it 'downloads the new version and checks the marker against the new version' do
          is_expected.to contain_archive('/var/lib/vaultwarden/bw_web_v2026.5.0.tar.gz').with(
            'creates' => '/var/lib/vaultwarden/web-vault',
          )
          is_expected.to contain_exec('remove stale web-vault').with_onlyif(
            '/usr/bin/test "$(cat /var/lib/vaultwarden/web-vault/.puppet_wv_version 2>/dev/null)" != "v2026.5.0"',
          )
        end

        it 'writes the new version to the marker file' do
          is_expected.to contain_file('/var/lib/vaultwarden/web-vault/.puppet_wv_version').with_content('v2026.5.0')
        end
      end

      context 'with web_vault => false' do
        let(:params) { { web_vault: false } }

        it { is_expected.not_to contain_class('vaultwarden::web_vault') }
        it { is_expected.to compile.with_all_deps }
      end
    end
  end
end
