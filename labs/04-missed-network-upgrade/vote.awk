{ text = text $0 }
END {
  start = index(text, "\"dso_rules\":")
  if (!start) exit
  rest = substr(text, start)
  at = index(rest, "\"config\":{")
  if (!at) exit
  rest = substr(rest, at + 9)
  depth = 0; quoted = 0; escaped = 0; config = ""
  for (i = 1; i <= length(rest); i++) {
    c = substr(rest, i, 1); config = config c
    if (escaped) { escaped = 0; continue }
    if (c == "\\") { escaped = 1; continue }
    if (c == "\"") { quoted = !quoted; continue }
    if (quoted) continue
    if (c == "{") depth++
    if (c == "}" && --depth == 0) break
  }
  schedule = "\"nextScheduledLogicalSynchronizerUpgrade\":{\"topologyFreezeTime\":\"" freeze "\",\"upgradeTime\":\"" upgrade "\",\"newPhysicalSynchronizerSerial\":\"1\",\"newPhysicalSynchronizerProtocolVersion\":\"" protocol "\"}"
  sub(/"nextScheduledLogicalSynchronizerUpgrade":null,?/, "", config)
  config = "{" schedule "," substr(config, 2)
  sub(/,}$/, "}", config)
  printf "{\"requester\":\"%s\",\"action\":{\"tag\":\"ARC_DsoRules\",\"value\":{\"dsoAction\":{\"tag\":\"SRARC_SetConfig\",\"value\":{\"newConfig\":%s}}}},\"url\":\"\",\"description\":\"Upgrade to protocol version %s\",\"expiration\":{\"microseconds\":\"60000000\"}}", party, config, protocol
}
