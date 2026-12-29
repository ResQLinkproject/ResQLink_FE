# ResQLink 앱

Flutter 앱(Android 우선). 서버, 장치와의 통신 규격은 ResQLink_BE 저장소의 `docs/contract.md`에 있다.

```
flutter test                     # 테스트
flutter test --update-goldens    # 화면을 바꾼 뒤 test/ui/screens 캡처 갱신

# 에뮬레이터에서, PC에 띄운 서버와 가짜 장치로 실행
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8091 --dart-define=FAKE_DEVICE=true

# 실제 서버에 붙는 설치 파일
flutter build apk --release --dart-define=API_BASE_URL=https://note20.tail791fb8.ts.net
```

- 배포판은 `https` 서버에만 접속한다.
- 프로젝트 경로에 한글이 있으면 `flutter analyze`가 멈춘다. 대신 `dart analyze lib test`를 쓴다.
- 글꼴 Pretendard는 SIL Open Font License 1.1을 따른다.
