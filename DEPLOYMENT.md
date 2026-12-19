# MancTalk – Server deployment

Deploy this repository as a separate Docker service, not as a replacement for any existing bot. Build from the root Dockerfile. HTTP port defaults to 8080 (or PORT supplied by host).

Required secret environment variables:
- GEMINI_API_KEY: Google Gemini API key
- GEMINI_MODEL: enabled Gemini model ID, without models/ prefix
- MANCTALK_TOKEN: independent long random authentication token, also entered in the iPhone app

Health endpoint: GET /health. Translation endpoint: POST /translate over HTTPS. Enter the complete HTTPS translation endpoint and MANCTALK_TOKEN in MancTalk settings. Never put secrets into GitHub source files. The service does not persist messages or log request bodies. Google receives text for translation; provider retention depends on account terms.

The iOS application is built separately through Xcode/GitHub Actions and requires Apple signing and provisioning before device installation. The server deployment does not install the keyboard.
