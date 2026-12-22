# 実装上の注意: 認証状態イベントの発行位置(S-04)

再レビューは Critical 0 / Important 0 / Suggestion 1。指摘を反映する。プラン(0002、0003)の構成は変えない。

- `fess:auth:state` は、`assets/auth.js` の `setLoggedIn()` / `setLoggedOut()` で認証状態(`api.setAuthenticated()`、`authState`、`currentUser`)を更新した直後、DOM 操作より前に出す。
- 理由: 両関数は `#auth-controls` がないと早期 return する。後ろに置くと、画面構成によって通知されない。
- テスト: `#auth-controls` がない DOM でもイベントが出ることを確認する(フェーズ2)。

対象フェーズはフェーズ2。`code-implementer` への依頼に本書を含める。
