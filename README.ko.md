<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="ListenMe 아이콘">
</p>

<h1 align="center">ListenMe</h1>

<p align="center">
  어떤 회의도, 어떤 방송도 언어 장벽 없이.<br>
  알아듣고, 말하고, 기록합니다. Mac, Windows, Linux, Android, iPhone, iPad에서 실시간 회의록, 이중 언어 기록, 자막, 동시통역을 제공합니다.
</p>

<p align="center">
  ListenMe는 <a href="https://github.com/wquguru/cicada">Cicada(知了)</a>에서 갈라져 나와 독자적으로 유지하는 포크이며, 업스트림 업데이트를 더 이상 따르지 않습니다.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.4%2B-black" alt="macOS 14.4+">
  <img src="https://img.shields.io/badge/Windows-10%202004%2B-black" alt="Windows 10 2004+">
  <img src="https://img.shields.io/badge/Ubuntu-22.04%2B-black" alt="Ubuntu 22.04+">
  <img src="https://img.shields.io/badge/Android-10%2B-black" alt="Android 10+">
  <img src="https://img.shields.io/badge/iOS-26%2B-black" alt="iOS 26+">
  <img src="https://img.shields.io/badge/%EB%9D%BC%EC%9D%B4%EC%84%A0%EC%8A%A4-Apache--2.0-blue" alt="Apache-2.0">
</p>

<p align="center">⭐ 쓸 만하다면 나중에 다시 찾기 쉽게 Star를 눌러 주세요</p>

<p align="center"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a></p>

> [!WARNING]
> **공지**: ListenMe는 어떤 암호화폐, 토큰, NFT와도 관련이 없습니다. 코인을 발행한 적이 없고 앞으로도 발행하지 않습니다.

회의를 하거나 라이브 방송을 볼 때, ListenMe는 실시간으로 이중 언어 자막을 보여주고 들으면서 체계적인 회의록을 작성합니다. 발언 차례가 되면 말하기 키(Mac은 오른쪽 `⌥`, Windows는 오른쪽 `Ctrl`, 변경 가능)를 누른 채 말하면 상대방이 회의에서 바로 번역된 음성을 듣습니다. ListenMe는 시스템 소리를 직접 읽기 때문에 회의에 봇을 넣지 않아 상대방은 전혀 눈치채지 못합니다. Apple silicon Mac에서는 인식이 모두 기기 안에서 이루어져 소리가 컴퓨터 밖으로 나가지 않습니다.

**사용 가능한 곳**: 컴퓨터에서 소리가 나는 모든 곳에서 쓸 수 있습니다. Tencent Meeting, Feishu, DingTalk, WeCom, Zoom, Teams, Google Meet, Webex, Discord, Telegram 음성 채팅은 물론 X Spaces, YouTube, Twitch, Bilibili 라이브, 팟캐스트 및 웹페이지도 지원합니다. 스마트폰에서는 시스템에서 통화 및 회의 앱 소리 녹음을 허용하지 않으므로, 스피커폰을 켜고 '대면' 모드를 사용하면 됩니다.

<p align="center">
  <img src="docs/demo.gif" width="800" alt="YouTube에서 재생 중인 Bloomberg 영어 라이브 방송과 오른쪽의 ListenMe가 실시간으로 정리한 중국어 회의록, 안건, 피시본 다이어그램, 하단의 이중 언어 자막">
</p>

## 지원 플랫폼

| 플랫폼 | 요구 사항 | 비고 |
|---|---|---|
| Mac | macOS 14.4+, Apple silicon / Intel | 모든 기능 지원. Apple silicon은 기기 내 음성 인식(키 없이도 사용 가능), Intel 버전은 클라우드 인식 서비스(Scribe 또는 Qwen) 필요 |
| Windows | Windows 10 2004+, x64 / ARM64 | OpenRouter, ZenMux 등 AI 서비스 키 필요. [windows/](windows/README.md) 참고 |
| Linux | Ubuntu 22.04 / 24.04 데스크톱 | AI 서비스 키 필요. 화면 공유 시 회의록 창이 보임. [linux/](linux/README.md) 참고 |
| Android | Android 10+ | AI 서비스 키 필요. 동영상·라이브 자막, 대면 통역. [android/](android/README.md) 참고 |
| iPhone / iPad | iOS / iPadOS 26+ | TestFlight 공개 베타. 기기 내 음성 인식(키 없이도 사용 가능). 마이크로 회의실을 듣고, 화면 방송으로 다른 앱 소리도 들음. 대면 통역. [아래](#iphone-및-ipad) 참고 |

Mac 버전은 [Releases](https://github.com/stephen198400/cicada/releases)에서 배포합니다. Windows, Linux, Android, iPhone, iPad 버전은 업스트림 Cicada에서 온 것으로, 코드는 이 저장소에 있지만 ListenMe에서는 아직 배포하지 않아 아래 파일 이름은 여전히 Cicada입니다. 아래 기능은 Mac 버전을 기준으로 설명합니다.

## 주요 기능

### 실시간 회의록 및 이중 언어 기록

들으면서 요약, 안건 요점, 결론, 할 일, 피시본 다이어그램, 인명·용어집을 정리하며, 결론이나 할 일을 클릭하면 원래 발언으로 바로 이동합니다. `⌘F`로 검색하면 잘못 인식된 동음이의어까지 함께 찾아줍니다.

AI 서비스를 연결하면 잘못 들은 인명과 용어를 그 자리에서 고칩니다. 발음이 같은 오타는 바로 고치고, 낯선 이름은 먼저 한 번 물어본 뒤 "네"라고 답하면 그다음부터 자동으로 고칩니다. 자주 쓰는 단어는 설정의 "단어 목록"에 미리 붙여 넣을 수 있습니다. 회의 후에도 "이 줄 고치기…"로 회의 전체의 같은 오류를 한꺼번에 고칠 수 있으며 언제든 되돌릴 수 있습니다.

### 실시간 자막 및 언어 감지

상대방이 말하기 시작하면 몇 초 안에 언어를 감지해 시스템 언어로 번역하며, `⌃⌥S`로 표시 방식을 전환합니다. 자막 바는 누군가 말할 때만 나타나고 마우스를 올리면 자동으로 투명해져 시야를 가리지 않습니다. Apple silicon 탑재 macOS 26에서는 15~30초 뒤에 기기에서 다시 듣고 보정하여 오타와 빠진 글자를 고칩니다.

### 오프라인 및 하이브리드 회의

"마이크 켜기"를 누르면 현장의 말을 기록합니다. 하이브리드 회의도 이 버튼 하나로 됩니다. 컴퓨터 소리는 "온라인", 마이크는 "현장"으로 표시해 하나의 기록에 함께 남깁니다(macOS 14와 15에서는 마이크를 켜면 현장 소리만 듣습니다). 스피커를 쓸 때는 자동으로 중복을 제거하며, 이어폰을 끼면 양쪽이 동시에 말해도 모두 기록합니다. Windows와 Linux도 규칙이 같습니다.

Mac에서는 버튼 옆 작은 화살표로 마이크(iPhone이나 회의용 마이크 등)만 따로 바꿀 수 있으며, 시스템 기본 설정은 건드리지 않습니다. 마이크로 들은 내용은 회의록에만 남고 회의로 보내지지 않습니다. 상대가 내 말을 듣게 하려면 아래 동시통역을 쓰세요.

### 동시통역

오른쪽 `⌥` 키를 누른 채 말하면 상대방이 회의 앱에서 번역된 음성을 듣습니다.

Mac에서는 "설정 › 동시통역"에서 "키 없이 말하기"를 켤 수도 있습니다. 회의를 듣는 동안 그냥 말을 꺼내면 회의 소리가 자동으로 줄고, 1초 멈추면 번역이 전달됩니다. 마이크를 켜 둔 동안에는 일시 정지되며, 주변에 사람이 있으면 다른 사람의 말이 내 말로 처리되지 않도록 다시 키 입력 방식으로 바꾸는 것이 좋습니다.

기능을 켜면 클릭 한 번으로 내려받아 설치하는 가상 드라이버 BlackHole 2ch로 시스템 마이크를 전환합니다. 자체 OpenAI 호환 서비스에 음성 모델을 설정하면 상대방은 자연스러운 목소리로 듣고, 설정하지 않으면 macOS 기본 음성을 씁니다.

<p align="center">
  <img src="docs/interpreting.png" width="640" alt="오른쪽 Option 말하기 키, 대상 언어, 음성 미리 듣기, macOS 음성이 표시된 동시통역 설정 화면">
</p>

### 회의 기록

이중 언어 기록, 회의록, 원본 녹음은 모두 기기에 저장됩니다. 아무 문장이나 클릭하면 그 위치부터 다시 들을 수 있고, 글자가 강조되며 함께 스크롤됩니다. 기기 내 성문 모델이 화자를 자동으로 구분하며(AI 서비스가 있으면 이름도 채움), 잘못 구분되면 언제든 이름을 바꾸거나 합칠 수 있습니다. Mac에서는 화자에게 이름을 붙이고 "이 목소리 기억"을 누르면(먼저 상대에게 알려 주세요) 이후 회의에서 바로 알아봅니다. 성문은 이 Mac에만 저장되며 "설정 › 일반 › 발화자 기억"에서 관리하거나 삭제할 수 있습니다. 현재 기록에 남는 내 발언은 말하기 키를 누르고 말한 내용뿐이며, 회의에서 바로 말한 부분은 [로드맵](#로드맵)을 참고하세요.

회의 후 회의록을 추가로 생성하거나 메인 창에서 요약·결론·할 일을 클릭해 바로 고치고, 언어를 잘못 골랐다면 녹음으로 "다시 받아쓰기"를 할 수 있으며, Markdown, Word, SRT 자막으로 내보내거나, "파일 › 녹음 또는 동영상 가져오기…"로 로컬 오디오·비디오를 변환할 수 있습니다. Mac의 "회의록 복사하기"(⇧⌘C)는 Feishu, Notion, Word에 붙이면 제목·목록·피시본 다이어그램이 그대로 들어가고, 채팅창에는 Markdown으로 붙습니다. "설정 › 일반 › 폴더에 저장"을 켜면 회의마다 Markdown(앞부분에 에이전트용 frontmatter 포함)으로 Obsidian 보관함 등의 폴더에 자동 저장되고, 이름을 바꾸거나 다시 정리하면 파일도 함께 갱신됩니다.

"공유…"를 누르면 회의록 링크(선택 시 이중 언어 전문 포함)를 만들 수 있으며, 유효 기간과 비밀번호 설정을 지원합니다. 업로드 전에는 키나 미공개 회사 정보 같은 민감한 내용을 자동으로 차단합니다.

<p align="center">
  <img src="docs/records.png" width="640" alt="구분된 화자 이름과 문장별 영중 이중 언어 기록이 표시된 회의 기록 창">
</p>

## 개인정보 보호 및 권한

**Apple silicon Mac**: 기본적으로 녹음과 음성 인식이 기기에서 이루어지며, 전송되는 것은 변환된 텍스트(번역 및 회의록 작성용)뿐입니다. 예외: "설정 › AI 서비스"에서 Scribe나 Qwen 인식, 또는 자체 서비스의 인식 모델을 고르면 소리가 해당 서비스로 전송됩니다. 키가 없어도 실시간 자막, 번역, 회의 기록, 동시통역을 모두 쓸 수 있으며, 실시간 회의록에는 AI 서비스가 필요합니다.

**iPhone 및 iPad**: Apple silicon Mac과 마찬가지로 녹음과 음성 인식이 기기에서 이루어지며, 전송되는 것은 변환된 텍스트(번역 및 회의록 작성용)뿐입니다. 키 없이도 자막, 번역, 회의 기록을 쓸 수 있고, 실시간 회의록에는 AI 서비스가 필요합니다.

**Intel Mac, Windows, Linux, Android**: 음성 인식이 클라우드에서 이루어지므로 AI 서비스 키를 꼭 입력해야 하며, 소리는 선택한 서비스로 나뉘어 전송됩니다. 녹음과 회의 기록은 여전히 기기에만 저장됩니다.

Mac 버전은 필요한 기능을 쓸 때만 권한을 요청하며, 거부해도 다른 기능은 문제없이 작동합니다.

| 권한 | 용도 | 허용하지 않을 경우 |
|---|---|---|
| 시스템 오디오 녹음(화면 및 시스템 오디오 녹음) | 시스템 소리를 듣고 자막 생성, 화면은 녹화하지 않음 | 자막과 회의록 사용 불가 |
| 마이크 | 길게 눌러 말하기나 "키 없이 말하기"로 동시통역, "마이크 켜기"를 눌러 회의실 소리 듣기 | 말하기 번역 및 회의실 듣기 불가 |
| 입력 모니터링 | 오른쪽 `⌥` 키 입력 감지(가로채거나 다른 키를 기록하지 않음) | `⌃`/`⌘` 조합 키로 바꾸면 권한 불필요 |
| 관리자 암호 | 가상 마이크 BlackHole 2ch 설치(한 번만 물어봄) | 상대방이 동시통역을 들을 수 없음, 나머지는 정상 작동 |

- **투명한 네트워크 연결**: 번역(`translate.googleapis.com`), 설정한 AI 서비스(예: `api.elevenlabs.io`, `dashscope.aliyuncs.com`), Apple 공증을 받은 BlackHole 드라이버 다운로드(SHA-256 대조), 하루 한 번 GitHub 업데이트 확인에만 인터넷에 연결합니다. 통계 수집이나 추적 코드, 자체 서버가 없습니다.
- **로컬 데이터 저장**: 기록과 녹음은 `~/Library/Application Support/LiveSubs`에 저장됩니다. 키와 목소리 샘플은 현재 시스템 계정만 읽을 수 있으며 Time Machine과 로그에 들어가지 않습니다.
- **화면 녹화 방지**: Mac에서 화면 공유, 화면 기록, 스크린샷에 회의록 창이 찍히지 않습니다. 시연 영상을 녹화하려면 "화면 공유 시 상대방에게 표시"를 수동으로 켜면 됩니다.

## 사용 모델

아래는 Apple silicon Mac 기준 구성입니다. 자체 서비스("기타(OpenAI 호환)")를 쓸 때는 "설정 › AI 서비스"에서 "음성과 텍스트를 내 서비스로만 전송"을 켜면 Google을 전혀 거치지 않습니다.

| 기능 | AI 서비스 설정 시 | 키 없음 / 대체 작동 시 |
|---|---|---|
| 음성 인식 및 언어 감지 | 기본은 Apple 기기 내 인식, ElevenLabs Scribe v3 Live / Qwen 스트리밍 인식도 선택 가능(컴퓨터 소리와 마이크를 따로 선택) | Apple `SpeechAnalyzer` / `SpeechTranscriber`(기기 내); macOS 14.4–15는 `SFSpeechRecognizer`(기기 내, 받아쓰기 필요) |
| 끝난 문장 번역 | `qwen-mt-flash`(Alibaba Cloud Model Studio), 시간 초과나 오프라인 시 텍스트 모델이 대신 처리 | Google 번역 → Apple `Translation`(기기 내, macOS 26 전용) |
| 말하는 중인 문장 번역 | LAN 서비스가 있으면 그것을, 없으면 Google 번역 | 문장 번역으로 바뀔 때까지 원문 표시 |
| 실시간 회의록, 회의 후 전체본 | 내 텍스트 모델(모든 OpenAI 호환 서비스) | 사용 불가 |
| 동시통역: 듣고 번역하기 | Apple 기기 내 인식 + 위 번역 체인 | 동일 |
| 동시통역: 음성 합성 | 내 서비스의 음성 모델 | Mac 기본 음성(`AVSpeechSynthesizer`) |
| 화자 구분 | WeSpeaker ResNet34-LM(앱에 포함, 기기 내 Core ML 실행) | 왼쪽과 같음 |

## AI 서비스 설정

모두 "설정 › AI 서비스"에서 합니다.

1. **클라우드 서비스**: Scribe v3 Live 인식에는 ElevenLabs 키를, `qwen-mt-flash` 번역과 Qwen 인식에는 Alibaba Cloud Model Studio(DashScope) 키를 붙여 넣으세요.
2. **로컬 및 기타 서비스(OpenAI 호환)**: 텍스트(회의록과 번역 대체), 음성(동시통역), 인식 각각의 주소, 키, 모델을 입력합니다. 로컬이나 LAN의 Ollama, vLLM, SGLang, Qwen3-ASR, Whisper, 또는 모든 OpenAI 호환 API를 쓸 수 있습니다.
3. **용도별 서비스**: 컴퓨터 소리와 마이크 인식, 번역, 회의록, 동시통역 음성을 각각 고릅니다.

연결에 실패하면 키, 모델, 프록시 중 무엇이 문제인지 설정에서 바로 알려 줍니다.

## 시스템 요구 사항 및 설치

설치 파일은 [Releases 페이지](https://github.com/stephen198400/cicada/releases/latest)에 있으며, Releases의 `checksums.txt`로 SHA-256을 대조할 수 있습니다.

### Mac

macOS 14.4 이상(Apple silicon 및 Intel 지원)이 필요합니다. Apple silicon의 경우 macOS 14.4–15에서는 먼저 시스템 설정 › 키보드에서 "받아쓰기"를 켜고 들을 언어를 추가해야 하며, macOS 26에서는 새 기기 내 모델을 바로 쓰므로 받아쓰기를 켤 필요가 없습니다. Intel 버전은 기기 내 인식이 안 되므로 클라우드 인식 서비스(Scribe 또는 Qwen)를 설정해야 합니다.

`ListenMe-<버전>-macOS-AppleSilicon.dmg` 또는 `ListenMe-<버전>-macOS-Intel.dmg`를 내려받아 응용 프로그램 폴더로 끌어다 놓으세요(`shasum -a 256 ListenMe-*.dmg`로 검증 가능). Apple 서명과 공증을 받아 더블클릭하면 바로 열립니다. 초기 안내에 따라 권한을 켜고 샘플 회의를 들어보면 됩니다.

<p align="center">
  <img src="docs/onboarding.png" width="640" alt="2인 샘플 회의를 재생하며 실시간 이중 언어 자막을 보여주는 초기 안내 2단계">
</p>

### Windows

Windows 10 2004 이상(x64 또는 Snapdragon ARM64)이 필요합니다. 설치 파일을 내려받아 더블 클릭하면 관리자 권한 없이 바로 설치됩니다. SmartScreen이 막으면 추가 정보 › 실행을 누르세요. 동시통역을 쓸 때는 무료 VB-Cable 가상 마이크를 설치하도록 안내합니다.

### Linux

Ubuntu 22.04 또는 24.04 데스크톱 버전(x86_64 또는 arm64)이 필요합니다. `Cicada-<버전>-Linux.tar.gz`를 내려받아 터미널에서 `tar xzf Cicada-<버전>-Linux.tar.gz && cicada-linux/install.sh`를 실행하세요. 동시통역은 드라이버 설치 없이 "Cicada 마이크"를 자동으로 만듭니다. Linux 창은 화면 공유를 피할 수 없어 회의록 창에 "화면 공유 시 이 창이 보입니다"라고 표시됩니다. "설정 › 일반 › 회의 녹음 저장"을 켜려면 AAC 인코더를 제공하는 시스템 서드파티 미디어 형식(예: `ubuntu-restricted-extras`)을 먼저 설치해야 합니다. "설정 › 단어 목록 › 회의 중 잘못 들은 단어 고치기"를 켜면 문장마다 텍스트 요청을 한 번 더 보냅니다.

### Android

Android 10 이상이 필요합니다. `Cicada-<버전>-Android.apk`를 내려받아 설치하세요. Android 15부터는 플로팅 자막을 처음 켤 때 앱 정보에서 제한된 설정을 먼저 허용해야 합니다. 마찬가지로 기기 내 성문으로 화자를 구분하고 "듣는 중"일 때 잘못 들은 단어를 실시간으로 고칩니다. 위챗 통화나 회의 앱 소리는 시스템이 내부 녹음을 막으므로 스피커폰을 켜고 "대면"으로 바꾸면 됩니다.

### iPhone 및 iPad

iOS / iPadOS 26 이상이 필요합니다. 지금은 공개 베타입니다. App Store에서 TestFlight를 설치한 뒤 iPhone이나 iPad에서 [초대 링크](https://testflight.apple.com/join/6qzpqJQf)를 여세요. 음성은 기기에서 인식하며 "자동 감지"가 언어를 알아냅니다. 키 없이도 자막, 번역, 회의 기록을 쓸 수 있고, 실시간 회의록에는 AI 서비스가 필요합니다.

마이크로 회의실 소리를 듣고, "대면 통역"은 번역을 스피커로 읽어 줍니다(핸즈프리도 지원). X Spaces나 동영상 등 다른 앱 소리를 들으려면 "소리 입력"에서 "휴대폰 소리"를 고르고 화면 방송을 시작하세요. 반향 제거를 쓰는 통화 앱은 무음으로 들어오며, Space에서 내가 한 말은 포함되지 않습니다. 다른 앱으로 말을 보낼 수는 없습니다. 녹음과 동영상은 "파일", 사진, 공유 메뉴에서 가져올 수 있습니다. 회의 기록은 Mac과 같은 형식이며 Markdown, Word, SRT로 내보내거나 공유 링크를 만들 수 있고, 사람의 목소리를 기억할 수도 있습니다. 듣는 동안 실시간 현황과 Dynamic Island에 표시되며, 동작 버튼, 제어 센터, Siri로 시작할 수 있습니다.

## 로드맵

우선순위 순이며, 원하는 항목이 있다면 Issue로 남겨 주세요. 자세한 내용은 [docs/ROADMAP.md](docs/ROADMAP.md)를 참고하세요.

- **Windows 정식 서명**: Windows 설치 파일에 정식 서명을 추가해 차단 팝업을 없애고(Mac 버전은 공증 완료) AI 키를 시스템 키체인에 보관.
- **다른 플랫폼의 성문 인식**: Mac은 이미 자주 회의하는 동료의 목소리를 기억해 다음 회의에서 자동으로 인식합니다. Windows, Linux, Android도 이어서 지원.
- **키 없이 쓰는 회의록**: 지원되는 Mac에서 Apple 기기 내 모델로 회의록 정리.
- **Android 앱 스토어 출시**: APK를 수동으로 설치할 필요 없음.
- **iPhone 및 iPad App Store 출시**: 지금은 TestFlight 공개 베타이며, 다음은 App Store 출시.

## 제거

ListenMe를 종료하고 응용 프로그램 폴더에서 휴지통으로 끌어다 놓으면 됩니다. 회의 기록과 녹음은 `~/Library/Application Support/LiveSubs`에 있으며 필요 없으면 수동으로 지우세요. 설정을 지우려면 다음을 실행하세요.

```bash
defaults delete com.stephen.ear
```

## 개발

Mac 버전은 Xcode Command Line Tools(`xcode-select --install`)만 설치하면 되며 서드파티 의존성이 없습니다. macOS 27에서 `SwiftUIMacros` 누락 오류가 나면 전체 Xcode를 설치하고 `sudo xcode-select -s /Applications/Xcode.app`을 실행하세요. 다른 플랫폼 빌드는 [windows/README.md](windows/README.md), [linux/README.md](linux/README.md), [android/README.md](android/README.md)를 참고하세요.

```bash
scripts/build.sh            # 개발 버전 빌드 → build/ListenMe.app (이름은 ListenMe Dev, 정식 버전과 동시 실행 가능)
open build/ListenMe.app
scripts/package.sh          # 정식 버전 DMG, zip 및 SHA-256 체크섬 패키징
```

코드 아키텍처는 [AGENTS.md](AGENTS.md)에 있습니다. `site/`의 웹사이트 소스(`scripts/site.py`로 생성)는 업스트림에서 이어받은 것이며, 업데이트 내역은 [CHANGELOG.md](CHANGELOG.md)에서 볼 수 있습니다.

## 라이선스

이 프로젝트는 [Apache-2.0](LICENSE) 라이선스로 공개되어 있습니다. 가상 마이크 드라이버 BlackHole 2ch는 GPL 라이선스를 따르며 설치 패키지에 포함되지 않고 설치를 누를 때 공식 주소에서 내려받습니다. 포함된 성문 모델은 [WeSpeaker](https://github.com/wenet-e2e/wespeaker)가 VoxCeleb으로 학습한 ResNet34-LM(CC BY 4.0 라이선스)이며 `scripts/convert-voiceprint.py`로 Core ML로 변환했습니다.
