@echo off
chcp 65001 >nul
REM ============================================================
REM  5 және 6-жұмыстарды бөлек commit-термен GitHub-қа жіберу
REM  Осы файлды ecu-locota папкасының ІШІНЕ көшіріп, екі рет басыңыз
REM ============================================================
cd /d %~dp0

if not exist .git (
  git init
  git branch -M main
  set /p REMOTE=GitHub репозиторийінің сілтемесін қойыңыз ^(https://github.com/.../....git^): 
  call git remote add origin %%REMOTE%%
)

REM ескі docs/diagrams қалтасы болса, жою (тапсырма талабы)
if exist docs\diagrams git rm -r -q --cached docs\diagrams 2>nul
if exist docs\diagrams rmdir /s /q docs\diagrams

echo.
echo [1/3] Репозиторий құрылымын жаңарту
git add README.md LICENSE .gitignore .vscode src docs/screenshots docs/API.md diagrams/01-usecase.* diagrams/02-class.* diagrams/03-activity.* diagrams/04-sequence.*
git commit -m "Репозиторий құрылымын жаңарту"

echo.
echo [2/3] 5-жұмыс: деректер қоры және архитектура
git add db diagrams/05-er.* diagrams/05-c4-context.* diagrams/05-c4-container.*
git commit -m "5-жұмыс: деректер қоры және архитектура"

echo.
echo [3/3] 6-жұмыс: интерфейс, тестілеу және қауіпсіздік
git add -A
git commit -m "6-жұмыс: интерфейс, тестілеу және қауіпсіздік"

git push -u origin main
pause
