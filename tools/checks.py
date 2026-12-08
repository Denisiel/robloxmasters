import shutil,subprocess,sys
checks=[['stylua','--check','src','tests'],['selene','src'],['luau-lsp','analyze','--definitions=types/globalTypes.d.luau','src'],['lune','run','tests/run.luau']]
failed=False
for cmd in checks:
 if not shutil.which(cmd[0]): print('MISSING:',cmd[0]);failed=True;continue
 result=subprocess.run(cmd);failed |= result.returncode!=0
sys.exit(1 if failed else 0)
