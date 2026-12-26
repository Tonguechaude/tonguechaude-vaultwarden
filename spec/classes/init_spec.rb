# frozen_string_literal: true

require 'spec_helper'

describe 'vaultwarden' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_file('/etc/vaultwarden/vaultwarden.env').with_show_diff(false) }

      context 'with manage_db but no db_password' do
        let(:params) { { manage_db: true, db_backend: 'postgresql' } }

        it { is_expected.to compile.and_raise_error(%r{db_password is required}) }
      end

      context 'with manage_db and a db_password' do
        # puppetlabs-postgresql can't auto-detect a default version on OS
        # releases newer than its own internal table (e.g. Ubuntu 26.04 at
        # the time of writing); pin it, same as a real deployer would.
        let(:pre_condition) do
          <<~PUPPET
            if $facts['os']['release']['major'] == '26.04' {
              class { 'postgresql::globals':
                manage_package_repo => false,
                version             => '18',
              }
            }
          PUPPET
        end
        let(:params) do
          {
            manage_db: true,
            db_backend: 'postgresql',
            db_password: sensitive('secret'),
          }
        end

        it { is_expected.to compile.with_all_deps }
      end

      context 'with manage_db and the sqlite backend' do
        let(:params) { { manage_db: true, db_backend: 'sqlite' } }

        it { is_expected.to compile.with_all_deps }
      end

      context 'with ensure => absent' do
        let(:params) { { ensure: 'absent' } }

        it { is_expected.to compile.with_all_deps }

        it 'stops and removes the service' do
          is_expected.to contain_systemd__unit_file('vaultwarden.service').with(
            'ensure' => 'absent',
            'enable' => false,
            'active' => false,
          )
        end

        it 'removes sources, configuration, user and group' do
          is_expected.to contain_file('/opt/vaultwarden').with_ensure('absent')
          is_expected.to contain_file('/etc/vaultwarden').with_ensure('absent')
          is_expected.to contain_user('vaultwarden').with_ensure('absent')
          is_expected.to contain_group('vaultwarden').with_ensure('absent')
        end

        it 'keeps the data directory and installed packages' do
          is_expected.not_to contain_file('/var/lib/vaultwarden')
          is_expected.not_to contain_package('build-essential')
        end

        it { is_expected.not_to contain_class('vaultwarden::web_vault') }
      end

      context 'with secrets containing systemd EnvironmentFile special characters' do
        let(:params) do
          {
            admin_token: sensitive('tok\\en"1'),
            mail_ensure: 'present',
            smtp_host: 'smtp.example.org',
            smtp_from: 'vault@example.org',
            smtp_password: sensitive('SY(sviU[FV,MIq@G1\\B8'),
          }
        end

        it 'quotes and escapes them so systemd hands them over verbatim' do
          is_expected.to contain_file('/etc/vaultwarden/vaultwarden.env')
            .with_content(%r{^ADMIN_TOKEN="tok\\\\en\\"1"$})
            .with_content(%r{^SMTP_PASSWORD="SY\(sviU\[FV,MIq@G1\\\\B8"$})
        end
      end

      context 'with a db_password containing URI-reserved characters' do
        let(:params) { { db_password: sensitive('p@ss:word/50%') } }

        it 'percent-encodes the userinfo part of DATABASE_URL' do
          is_expected.to contain_file('/etc/vaultwarden/vaultwarden.env')
            .with_content(%r{^DATABASE_URL=postgresql://vaultwarden:p%40ss%3Aword%2F50%25@localhost:5432/vaultwarden$})
        end
      end
    end
  end
end
