# Market Time Vim 배포 안내

앱만 설치하려면 `Release/Market-Pair.zip`을 풀고 **Market Time Vim.app**을 응용 프로그램 폴더로 옮기세요. Apple Silicon과 macOS 14 이상이 필요합니다. Apple 공증을 받지 않은 로컬 서명 앱이라 다른 Mac에서 첫 실행이 차단될 수 있습니다.

## 검증과 게시

키트 전체를 압축 해제하고 같은 폴더에 유지하세요. 두 명령 모두 macOS의 Git과 Swift 명령줄 도구를 사용합니다.

1. **Verify.command**를 열면 오프라인에서 소스와 체크섬, 업데이트 목록과 앱 ZIP의 서명, 앱과 위젯의 버전을 확인합니다.
2. **Publish.command**를 열면 현재 GitHub CLI 계정으로 [kungbi/market-time-vim](https://github.com/kungbi/market-time-vim)에 게시합니다. 네트워크와 저장소 쓰기 권한이 필요합니다. 계정을 바꿔야 하면 터미널에서 `gh auth switch -h github.com`을 사용하세요.
3. 게시 명령은 검증한 커밋을 main에 올리고 GitHub 릴리스를 생성합니다. 공개 업데이트 주소와 다운로드 파일까지 대조한 뒤 이 폴더에 `verified-commit`을 남깁니다. 게시 후 앱의 **Settings → Check for Updates…**에서 확인할 수 있습니다.

이미 공개된 같은 버전은 다운로드한 파일만 대조합니다. 연결이 끊긴 뒤에는 같은 명령을 다시 실행해도 됩니다. 같은 버전의 초안이나 릴리스가 없는 태그가 있으면 중단하므로 GitHub에서 먼저 확인하세요. 원격 변경을 강제로 덮어쓰지 않습니다.

## 복구와 다음 버전

`Market-Pair-Source.zip`은 소스만 담은 파일입니다. Git 이력까지 복원하려면 이 폴더에서 다음 명령을 실행하세요.

```sh
git clone --branch main ./Market-Pair.bundle MarketPair
cd MarketPair
git remote set-url origin https://github.com/kungbi/market-time-vim.git
```

다음 버전은 복원한 프로젝트의 README에 따라 준비하세요. 새 업데이트를 서명할 때 필요한 개인 키는 이 키트에 포함되지 않습니다. 기존 키를 안전한 곳에 별도로 보관하세요. GitHub 릴리스에는 앱 ZIP, appcast.xml, SHA256SUMS 세 파일만 올라갑니다.
