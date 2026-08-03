# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'vaultwarden class' do
  context 'with default parameters' do
    it 'works idempotently with no errors' do
      pp = <<-EOS
        #{POSTGRESQL_GLOBALS_PIN}
        class { 'vaultwarden':
          domain      => 'https://localhost',
          db_backend  => 'postgresql',
          db_password => Sensitive('testpassword'),
          manage_db   => true,
          log_file    => '/var/log/vaultwarden/vaultwarden.log',
        }
      EOS
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    describe service('vaultwarden') do
      it { is_expected.to be_enabled }
      it { is_expected.to be_running }
    end

    it 'serves the liveness endpoint and the web-vault' do
      curl_with_retries('wait for vaultwarden', hosts, 'http://localhost:8080/alive', 0)
      expect(on(hosts, "curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/alive").first.stdout).to eq('200')
      expect(on(hosts, "curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/").first.stdout).to eq('200')
    end

    it 'serves the liveness endpoint over HTTPS through the reverse proxy' do
      expect(on(hosts, "curl -sk -o /dev/null -w '%{http_code}' https://localhost/alive").first.stdout).to eq('200')
    end

    it 'serves the web-vault over HTTPS through the reverse proxy' do
      expect(on(hosts, "curl -sk -o /dev/null -w '%{http_code}' https://localhost/").first.stdout).to eq('200')
      expect(on(hosts, 'curl -sk https://localhost/').first.stdout).to include('Vaultwarden Web')
    end

    it 'writes logs to the log file and sets up rotation' do
      expect(on(hosts, 'test -s /var/log/vaultwarden/vaultwarden.log && echo ok').first.stdout.strip).to eq('ok')
      expect(on(hosts, 'logrotate -d /etc/logrotate.d/vaultwarden 2>&1').first.exit_code).to eq(0)
    end
  end

  context 'with an admin token' do
    it 'works idempotently with no errors' do
      pp = <<-EOS
        #{POSTGRESQL_GLOBALS_PIN}
        class { 'vaultwarden':
          domain      => 'https://localhost',
          db_backend  => 'postgresql',
          db_password => Sensitive('testpassword'),
          manage_db   => true,
          admin_token => Sensitive('test-admin-token-do-not-use-in-prod'),
        }
      EOS
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    it 'exposes the /admin login page' do
      curl_with_retries('wait for vaultwarden', hosts, 'http://localhost:8080/alive', 0)
      expect(on(hosts, "curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/admin").first.stdout).to eq('200')
    end
  end

  context 'with SMTP enabled' do
    it 'works idempotently with no errors' do
      pp = <<-EOS
        #{POSTGRESQL_GLOBALS_PIN}
        class { 'vaultwarden':
          domain        => 'http://localhost:8080',
          db_backend    => 'postgresql',
          db_password   => Sensitive('testpassword'),
          manage_db     => true,
          mail_ensure   => 'present',
          smtp_host     => 'smtp.example.org',
          smtp_from     => 'noreply@example.org',
          smtp_port     => 587,
          smtp_security => 'starttls',
          smtp_username => 'noreply@example.org',
          smtp_password => Sensitive('placeholder'),
        }
      EOS
      apply_manifest(pp, catch_failures: true)
      apply_manifest(pp, catch_changes: true)
    end

    it 'writes SMTP_HOST to the env file' do
      env = on(hosts, 'cat /etc/vaultwarden/vaultwarden.env').first.stdout
      expect(env).to include('SMTP_HOST=smtp.example.org')
      expect(env).to include('SMTP_FROM=noreply@example.org')
      expect(env).to include('SMTP_PORT=587')
      expect(env).to include('SMTP_SECURITY=starttls')
    end
  end
end
