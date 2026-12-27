# frozen_string_literal: true

require 'spec_helper'

# vaultwarden::install is private, so it is tested through the public class
describe 'vaultwarden' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      it { is_expected.to contain_class('vaultwarden::install') }

      it { is_expected.to contain_group('vaultwarden').with_ensure('present') }

      it do
        is_expected.to contain_user('vaultwarden').with(
          'ensure' => 'present',
          'gid'    => 'vaultwarden',
          'system' => true,
          'shell'  => '/usr/sbin/nologin',
        )
      end

      it 'manages its own directory, not a shared system path' do
        is_expected.to contain_file('/opt/vaultwarden').with_ensure('directory')
        is_expected.not_to contain_file('/opt')
      end

      it do
        is_expected.to contain_archive('/opt/vaultwarden/vaultwarden-1.36.0.tar.gz').with(
          'source'       => 'https://github.com/dani-garcia/vaultwarden/archive/refs/tags/1.36.0.tar.gz',
          'extract_path' => '/opt/vaultwarden',
        )
      end

      it 'downloads rustup-init verified against its published checksum' do
        url = "https://static.rust-lang.org/rustup/dist/#{os_facts[:os]['hardware']}-unknown-linux-gnu/rustup-init"
        is_expected.to contain_archive('/home/vaultwarden/rustup-init').with(
          'source'        => url,
          'checksum_url'  => "#{url}.sha256",
          'checksum_type' => 'sha256',
          'creates'       => '/home/vaultwarden/.cargo/bin/cargo',
        )
      end

      it do
        is_expected.to contain_exec('install rust toolchain').with(
          'user'    => 'vaultwarden',
          'creates' => '/home/vaultwarden/.cargo/bin/cargo',
        ).that_comes_before('Exec[compile vaultwarden]')
      end

      it do
        is_expected.to contain_exec('compile vaultwarden').with(
          'command' => 'cargo +stable build --release --features postgresql',
          'user'    => 'vaultwarden',
          'creates' => '/opt/vaultwarden/vaultwarden-1.36.0/target/release/vaultwarden',
        )
      end

      it do
        is_expected.to contain_file('/var/lib/vaultwarden').with(
          'ensure' => 'directory',
          'owner'  => 'vaultwarden',
          'mode'   => '0750',
        )
      end

      context 'with manage_dependencies => false' do
        let(:params) { { manage_dependencies: false } }

        it { is_expected.not_to contain_package('build-essential') }
        it { is_expected.not_to contain_package('rustup') }
        it { is_expected.to compile.with_all_deps }
      end

      context 'with purge_distro_rustup => true (default)' do
        it { is_expected.to contain_package('rustup').with_ensure('absent') }
      end

      context 'with purge_distro_rustup => false' do
        let(:params) { { purge_distro_rustup: false } }

        it { is_expected.not_to contain_package('rustup') }
        it { is_expected.to compile.with_all_deps }
      end

      context 'with db_backend => mysql' do
        let(:params) { { db_backend: 'mysql' } }

        it { is_expected.to contain_package('libmariadb-dev') }
        it { is_expected.to contain_exec('compile vaultwarden').with_command('cargo +stable build --release --features mysql') }
      end
    end
  end
end
