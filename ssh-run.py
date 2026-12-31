#!/usr/bin/env python3
# اجرای دستور روی سرور از روی کامپیوتر شما (paramiko) — اعتبار از deploy.json همین پوشه
# نصب پیش‌نیاز: pip install paramiko
# مثال: python3 ssh-run.py "cd /www/wwwroot/vodda/bashar && git log --oneline -3" 60
import json, sys, os, paramiko

CFG = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'deploy.json')

def main():
    cmd = sys.argv[1]
    timeout = int(sys.argv[2]) if len(sys.argv) > 2 else 60
    cfg = json.load(open(CFG))
    cli = paramiko.SSHClient()
    cli.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    cli.connect(cfg['ip'], username=cfg['username'], password=cfg['password'],
                timeout=25, banner_timeout=25, auth_timeout=25,
                allow_agent=False, look_for_keys=False)
    stdin, stdout, stderr = cli.exec_command(cmd, timeout=timeout)
    out = stdout.read().decode('utf-8', 'replace')
    err = stderr.read().decode('utf-8', 'replace')
    code = stdout.channel.recv_exit_status()
    cli.close()
    if out:
        print(out, end='' if out.endswith('\n') else '\n')
    if err:
        print('[stderr]', err.strip()[:2000], file=sys.stderr)
    sys.exit(code)

if __name__ == '__main__':
    main()
