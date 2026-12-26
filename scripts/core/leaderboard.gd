class_name Leaderboard
extends RefCounted
## リーダーボードのサーバー（FireStartServer、#154）とのやり取りの決まり。通信そのものは LeaderboardView が行う。
## サーバーは FireStartBeta の Pages からのリクエストだけを受ける。ほかの場所（試遊の配信・localhost・エディタ）では手元のサーバーを読む。

## 本番のサーバー。
const PROD_API := "https://firestart-server.naotoanzai50.workers.dev"
## FireStartBeta の Pages のホスト。ここから開いたときだけ本番を読む。
const PAGES_HOST := "useai-seaurchinplease.github.io"
## 手元のサーバー（FireStartServer の npm run dev）。試遊の配信（tailnet の https）からは、同じ機械の 18787 番で中継する。
const LOCAL_PORT := 8787
const TAILNET_PORT := 18787
const SEASON := 1
## 上位何件を出すか。サーバーも 10 件までしか残さない。
const SIZE := 10
## これより待っても返事がなければ諦める（秒）。
const TIMEOUT := 8.0
const NAME_MAX := 16


## 開いた場所から、読むサーバーと記録の分け方（main / dev / local）を決める。
## host と path は Web 版のページの location.hostname と pathname。Web 版でないときは host を空にする。
static func target(host: String, path: String) -> Dictionary:
	if host == PAGES_HOST:
		return {"api": PROD_API, "env": "dev" if path.contains("/dev/") else "main"}
	if host.ends_with(".ts.net"):
		return {"api": "https://%s:%d" % [host, TAILNET_PORT], "env": "local"}
	return {"api": "http://localhost:%d" % LOCAL_PORT, "env": "local"}


static func board_url(where: Dictionary, mode: String = "endless") -> String:
	var url := "%s/runs?season=%d&env=%s" % [where.api, SEASON, where.env]
	if mode != "endless":
		url += "&mode=" + mode
	return url + "&limit=%d" % SIZE


## GET /runs の返事を、出せる行だけの配列にする。形が違えば null（読めなかったのと同じに扱う）。
static func parse_runs(text: String) -> Variant:
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary or not data.get("runs") is Array:
		return null
	var rows: Array[Dictionary] = []
	for run: Variant in data.runs:
		if not run is Dictionary:
			return null
		var r: Dictionary = run
		if not (r.get("rank") is float and r.get("name") is String and r.get("phase") is float
				and r.get("temperature") is float and r.get("time_ms") is float):
			return null
		rows.append({"id": int(r.get("id", 0)), "rank": int(r.rank), "name": (r.name as String).left(NAME_MAX), "phase": int(r.phase),
			"temperature": int(r.temperature), "seconds": int(r.time_ms) / 1000, "time_ms": int(r.time_ms)})
		if rows.size() == SIZE:
			break
	return rows


## 時間は結果の表と同じ「分:秒」。
static func format_time(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


static func register_url(where: Dictionary) -> String:
	return "%s/runs" % where.api


## このランが今の上位に入ったら何位か。10 位以内に入らなければ 0。
## 並びは到達フェーズ → 温度で、同点なら先に登録した方が上（サーバーと同じ）なので、同点の行は上に数える。
static func rank_of(rows: Array[Dictionary], phase: int, temperature: int) -> int:
	var above := 0
	for row in rows:
		if row.phase > phase or (row.phase == phase and row.temperature >= temperature):
			above += 1
	return above + 1 if above < SIZE else 0


## タイムアタックは速い順。同タイムの行も上に数える。
static func time_attack_rank_of(rows: Array[Dictionary], time_ms: int) -> int:
	if time_ms <= 0:
		return 0
	var above := 0
	for row in rows:
		if row.time_ms <= time_ms:
			above += 1
	return above + 1 if above < SIZE else 0


## POST /runs に送る中身。cause はサーバーの決まり（英小文字）で送る。
static func run_payload(env: String, name: String, phase: int, temperature: int, seconds: float, cause: String, mode: String = "endless", seed: int = 0) -> Dictionary:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	if not RegEx.create_from_string("^[0-9A-Za-z._-]{1,40}$").search(version):
		version = "local"
	var payload := {"season": SEASON, "env": env, "name": name.strip_edges(), "phase": phase, "temperature": temperature,
		"time_ms": floori(seconds * 1000.0), "cause": cause, "version": version, "seed": seed}
	if mode == "time_attack":
		payload["mode"] = mode
		payload["phase"] = Rules.TIME_ATTACK_GOAL
		payload["time_ms"] = maxi(1, roundi(seconds * 1000.0))
		payload["cause"] = "goal"
	return payload


## 名前を入れる窓で、送る前に名前を確かめる。よければ空文字、だめなら理由。
static func name_problem(name: String) -> String:
	var trimmed := name.strip_edges()
	if trimmed.is_empty():
		return "名前を入れてください"
	if trimmed.length() > NAME_MAX:
		return "名前は %d 文字までです" % NAME_MAX
	return ""


## 登録の返事が失敗だったときに出す文。
static func register_error_text(result: int, code: int, body: String) -> String:
	if result != HTTPRequest.RESULT_SUCCESS or code == 0:
		return "送れませんでした。通信を確かめて、もう一度押してください"
	var data: Variant = JSON.parse_string(body)
	var error: String = data.get("error", "") if data is Dictionary else ""
	match code:
		409:
			if error == "not_personal_best":
				return "同じ名前で、これより良い記録がもう載っています。別の名前にしてください"
			return "ほかの人に先を越されて、10 位以内に入れませんでした"
		429:
			return "続けて登録しすぎです。1 分ほど待ってから押してください"
		400:
			return "名前を確かめてください（1〜%d 文字、改行なし）" % NAME_MAX
	return "登録できませんでした（%d）" % code
