# frozen_string_literal: true

require 'spec_helper'

# vaultwarden::logs is private, so it is tested through the public class
describe 'vaultwarden' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      context 'without log_file (default: journald only)' do
        it { is_expected.not_to contain_class('vaultwarden::logs') }
        it { is_expected.not_to contain_logrotate__rule('vaultwarden') }

        it 'sets LOG_LEVEL but no LOG_FILE' do
          is_expected.to contain_file('/etc/vaultwarden/vaultwarden.env')
            .with_content(%r{^LOG_LEVEL=info$})
            .without_content(%r{^LOG_FILE=})
        end
      end

      context 'with log_file' do
        let(:params) { { log_file: '/var/log/vaultwarden/vaultwarden.log' } }

        it { is_expected.to compile.with_all_deps }

        it 'manages the dedicated log directory' do
          is_expected.to contain_file('/var/log/vaultwarden').with(
            'ensure' => 'directory',
            'owner'  => 'vaultwarden',
            'group'  => 'vaultwarden',
            'mode'   => '0750',
          )
        end

        it 'sets LOG_FILE in the env file' do
          is_expected.to contain_file('/etc/vaultwarden/vaultwarden.env')
            .with_content(%r{^LOG_FILE=/var/log/vaultwarden/vaultwarden\.log$})
        end

        it 'allows writing to the log directory despite ProtectSystem=strict' do
          is_expected.to contain_file('/etc/systemd/system/vaultwarden.service')
            .with_content(%r{^ReadWritePaths=/var/log/vaultwarden$})
        end

        it 'rotates the log with copytruncate as the vaultwarden user' do
          is_expected.to contain_logrotate__rule('vaultwarden').with(
            'path'         => '/var/log/vaultwarden/vaultwarden.log',
            'rotate'       => 14,
            'rotate_every' => 'daily',
            'copytruncate' => true,
            'su'           => true,
            'su_user'      => 'vaultwarden',
            'su_group'     => 'vaultwarden',
          )
        end

        context 'and manage_logrotate => false' do
          let(:params) { super().merge(manage_logrotate: false) }

          it { is_expected.not_to contain_logrotate__rule('vaultwarden') }
          it { is_expected.to contain_file('/var/log/vaultwarden') }
          it { is_expected.to compile.with_all_deps }
        end

        context 'and custom rotation settings' do
          let(:params) { super().merge(logrotate_rotate: 30, logrotate_frequency: 'weekly') }

          it { is_expected.to contain_logrotate__rule('vaultwarden').with('rotate' => 30, 'rotate_every' => 'weekly') }
        end
      end

      context 'with log_file directly in /var/log' do
        let(:params) { { log_file: '/var/log/vaultwarden.log' } }

        it { is_expected.to compile.and_raise_error(%r{dedicated directory}) }
      end

      context 'with log_file and ensure => absent' do
        let(:params) { { log_file: '/var/log/vaultwarden/vaultwarden.log', ensure: 'absent' } }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.not_to contain_class('vaultwarden::logs') }
        it { is_expected.to contain_file('/etc/logrotate.d/vaultwarden').with_ensure('absent') }
        it { is_expected.not_to contain_file('/var/log/vaultwarden') }
      end
    end
  end
end
