const $ = (id) => document.getElementById(id);
const names = {
  win: "승리",
  injury: "부상",
  lose: "패배",
  surrender: "항복",
  roundLimit: "상한",
  stepLimit: "단계 초과",
  exception: "예외",
  unsupported: "미지원",
  unavailable: "선택 불가",
  retreated: "사전 도주",
  released: "보내 줌",
  evade: "도주",
};
const esc = (s) =>
  String(s)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;");
const pct = (x) => (100 * x).toFixed(1) + "%";
const fmt = (n) => n.toLocaleString("ko-KR");
let data,
  filtered = [],
  mode = "safety",
  active,
  record,
  page = 0,
  request = 0,
  running = 0;
const pageSize = 40;
const axes = {
  size: "size",
  level: "level",
  mix: "mix",
  countFilter: "count",
  enemyLevel: "enemyLevel",
};
function clearFilters() {
  for (const id of ["group", "ep", "status", "query", ...Object.keys(axes)])
    $(id).value = "";
}
async function api(path, body) {
  const response = await fetch(
    path,
    body
      ? {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(body),
        }
      : {},
  );
  const result = await response.json();
  if (!response.ok) throw Error(result.error || response.status);
  return result;
}
function options(id, obj) {
  for (const [value, label] of Object.entries(obj))
    $(id).add(new Option(label, value));
  $(id).onchange = filter;
}
function filter() {
  page = 0;
  const q = $("query").value.toLowerCase().trim().split(/\s+/);
  filtered = data.rows.filter(
    (r) =>
      Object.entries(axes).every(
        ([id, key]) => !$(id).value || String(r[key]) === $(id).value,
      ) &&
      (!$("group").value || r.group === $("group").value) &&
      (!$("ep").value || r.episode === +$("ep").value) &&
      (!$("status").value ||
        ($("status").value === "changed"
          ? r.changed
          : r[mode][$("status").value])) &&
      q.every((k) =>
        [r.id, r.species, r.mix, r.variable, r.group]
          .join(" ")
          .toLowerCase()
          .includes(k),
      ),
  );
  const sums = {};
  for (const r of filtered)
    for (const [k, v] of Object.entries(r[mode])) sums[k] = (sums[k] || 0) + v;
  $("total").textContent = fmt(filtered.length) + "개 조건";
  $("summary").textContent = Object.entries(sums)
    .map(([k, v]) => names[k] + " " + fmt(v))
    .join("  /  ");
  const row = filtered.includes(active) ? active : filtered[0];
  page = Math.max(0, Math.floor(filtered.indexOf(row) / pageSize));
  select(row);
}
function draw() {
  $("page").textContent =
    (filtered.length ? page + 1 : 0) +
    " / " +
    Math.ceil(filtered.length / pageSize);
  $("prev").disabled = !page;
  $("next").disabled = (page + 1) * pageSize >= filtered.length;
  document.querySelector("#list tbody").innerHTML = filtered
    .slice(page * pageSize, (page + 1) * pageSize)
    .map((r) => {
      const c = r[mode],
        w = c.win || 0,
        i = c.injury || 0,
        l = c.lose || 0;
      const levels = r.variable.startsWith("3-10") ? "3~5" : r.level;
      const enemyLevel = r.group === "자원" ? "혼합" : r.enemyLevel;
      return (
        '<tr data-id="' +
        r.id +
        '" class="' +
        (r === active ? "selected" : "") +
        '"><td>' +
        r.id +
        (r.changed ? " Δ" : "") +
        "</td><td>" +
        r.mix +
        " " +
        r.size +
        "인 <small>Lv." +
        levels +
        "</small></td><td>" +
        r.species +
        " ×" +
        r.count +
        " <small>Lv." +
        enemyLevel +
        "</small></td><td>" +
        r.variable +
        "</td><td>" +
        w +
        "/" +
        data.seeds.length +
        "</td><td>" +
        i +
        "</td><td>" +
        l +
        "</td><td>" +
        (data.seeds.length - w - i - l) +
        "</td></tr>"
      );
    })
    .join("");
}
function cancel() {
  running++;
  $("stop").disabled = true;
  $("run").disabled = false;
}
async function select(row) {
  const ticket = ++request;
  cancel();
  active = row;
  record = null;
  draw();
  if (row) history.replaceState(null, "", "#" + row.id);
  $("controls").hidden = true;
  $("detail").textContent = row
    ? "기록을 여는 중입니다"
    : "조건에 맞는 결과가 없습니다.";
  if (!row) return;
  const res = await api("/case?id=" + row.id);
  if (ticket !== request) return;
  record = res;
  $("controls").hidden = false;
  const r = res.current[mode],
    n = data.seeds.length,
    t = r.totals;
  const counts = Object.entries(r.counts);
  const banner = counts
    .map(
      ([k, v]) =>
        '<div class="' + k + '" style="width:' + pct(v / n) + '"></div>',
    )
    .join("");
  const legend = counts
    .map(
      ([k, v]) => '<span class="' + k + '">' + names[k] + " " + v + "</span>",
    )
    .join("");
  const metrics = {
    "평균 라운드": (t.rounds / n).toFixed(1),
    "첫 턴 피해¹": pct(t.firstDamage / n),
    "행동 불가": t.down + "회",
    사망: t.dead + "회",
    "평균 MP": (t.mp / n).toFixed(1),
    "평균 화살": (t.arrows / n).toFixed(1),
    "평균 금화": fmt(t.gold / n),
    "항복 제안": t.surrenders + "회",
  };
  const delta = res.delta?.[mode];
  $("detail").innerHTML =
    "<small>" +
    row.id +
    "　" +
    row.group +
    "　" +
    row.episode +
    "부　" +
    row.variable +
    "</small><h2>" +
    row.mix +
    " " +
    row.size +
    "인 vs " +
    row.species +
    " " +
    row.count +
    "명</h2>" +
    "<p>레벨 합 " +
    row.allyPower +
    " 대 " +
    row.enemyPower +
    "　등급 " +
    row.grade +
    "　" +
    (res.current.start.menuAuto ? "자동 허용" : "강제 자동") +
    "</p>" +
    "<strong>승리 " +
    pct((r.counts.win || 0) / n) +
    "</strong>　" +
    (r.counts.win || 0) +
    " / " +
    n +
    '<div class="strip">' +
    banner +
    '</div><div class="legend">' +
    legend +
    "</div>" +
    (data.compared
      ? "<p>기준 승리 " +
        (res.baseline[mode].counts.win || 0) +
        "회　변경 시드 " +
        (delta?.changedSeeds.join(", ") || "없음") +
        "</p>"
      : "") +
    '<div class="metrics">' +
    Object.entries(metrics)
      .map(([k, v]) => "<div>" + k + "<b>" + v + "</b></div>")
      .join("") +
    "</div>" +
    "<p>¹ 첫 라운드 최대 개인 HP 감소율의 평균<br>좌석별 평균 경험치　" +
    Object.entries(r.xp)
      .map(([k, v]) => k + "번 " + fmt(v / n))
      .join(" / ") +
    "</p>" +
    "<p>" +
    res.setup.party.map((c) => esc(c.name) + " Lv." + c.level).join(" / ") +
    "</p>";
  const evaluation=res.evaluation;
  const ignored=new Set();
  if(evaluation){
    const v=evaluation[mode];
    for(const seeds of Object.values(v.excluded))for(const seed of seeds)ignored.add(seed);
    const labels={basic:"기본",current:"현재",autoIndividual:"자동 개인합",autoTeam:"자동 팀합"};
    const table=Object.entries(labels).map(([key,label])=>{
      const {ally,enemy}=evaluation.powers[key];
      const ratio=enemy>0?(ally/enemy).toFixed(2):"–";
      return '<tr><td>'+label+'</td><td>'+fmt(Math.round(ally))+'</td><td>'+fmt(Math.round(enemy))+'</td><td>'+ratio+'</td></tr>';
    }).join("");
    $("detail").insertAdjacentHTML("beforeend",'<details open><summary>전투력 가설 v1 · 기준 실행</summary>'+
    '<p>평가 대상 승리 '+(v.n?v.wins+' / '+v.n:'집계 제외')+
    '　물리 저항 예외 '+ignored.size+'회　50라운드 초과 '+Object.values(v.over["50"]).reduce((s,n)=>s+n,0)+'회</p>'+
    '<table><thead><tr><th>가설</th><th>아군</th><th>적군</th><th>비율</th></tr></thead><tbody>'+table+
    '</tbody></table><p>예외 시드는 *로 표시합니다. 위 원본 집계에는 포함됩니다.</p></details>');
  }
  $("seeds").innerHTML = r.statuses
    .map(
      (k, i) =>
        '<button data-index="' +
        i +
        '" class="' +
        k +
        '">' +
        data.seeds[i] +
        (ignored.has(data.seeds[i])?"*":"") +
        " " +
        names[k] +
        "</button>",
    )
    .join("");
  reset();
  grid(row);
}
function grid(row) {
  const other = data.rows.filter((r) =>
    [
      "group",
      "variable",
      "episode",
      "species",
      "level",
      "enemyLevel",
      "mix",
    ].every((k) => r[k] === row[k]),
  );
  $("matrix").hidden = other.length < 2;
  const sizes = [...new Set(other.map((r) => r.size))].sort();
  const counts = [...new Set(other.map((r) => r.count))].sort();
  $("grid").innerHTML =
    "<p>행은 아군, 열은 적 인원입니다. 칸을 눌러 기록을 엽니다.</p><table><thead><tr><th>인원</th>" +
    counts.map((n) => "<th>" + n + "</th>").join("") +
    "</tr></thead><tbody>" +
    sizes
      .map(
        (size) =>
          "<tr><td>" +
          size +
          "</td>" +
          counts
            .map((n) => {
              const cell = other.find((r) => r.size === size && r.count === n);
              return (
                "<td>" +
                (cell
                  ? '<button class="' +
                    (cell === row ? "on" : "") +
                    '" data-id="' +
                    cell.id +
                    '">' +
                    (cell[mode].win || 0) +
                    "</button>"
                  : "–") +
                "</td>"
              );
            })
            .join("") +
          "</tr>",
      )
      .join("") +
    "</tbody></table>";
}
function reset() {
  $("setup").value = JSON.stringify(record.setup, null, 2);
  $("live").textContent = "";
  $("opening").value = "normal";
  $("count").value = data.seeds.length;
  $("seed").value = data.seeds[0];
}
function jump(event) {
  const id = event.target.closest("[data-id]")?.dataset.id;
  if (!id) return;
  const row = data.rows.find((r) => r.id === id);
  if (!filtered.includes(row)) {
    clearFilters();
    active = row;
    filter();
  } else {
    page = Math.floor(filtered.indexOf(row) / pageSize);
    select(row);
  }
}
async function replay(i) {
  const seed = data.seeds[i];
  const expected = record.current[mode].signatures[i];
  $("logtitle").textContent = active.id + "　시드 " + seed;
  $("log").textContent = "재생 중입니다";
  document.querySelector("dialog").showModal();
  const r = await api("/simulate", {
    setup: record.setup,
    policy: data.policies[mode],
    seed,
    trace: true,
    expected,
  });
  const rounds = {};
  for (const step of r.log) {
    const a = (rounds[step.round] ??= []);
    if (step.command) a.push("명령 " + JSON.stringify(step.command));
    for (const e of step.events)
      a.push(e.type + " " + JSON.stringify({ ...e, type: undefined }));
    if (step.hp) a.push("HP　" + step.hp.join(" / "));
  }
  $("log").innerHTML =
    '<p class="' +
    (r.matches ? "" : "warn") +
    '">' +
    names[r.status] +
    " · " +
    r.rounds +
    "라운드 · " +
    (r.matches ? "저장한 지표와 일치" : "저장한 지표와 다름") +
    "</p>" +
    "<details><summary>최종 상태와 정산</summary><pre>" +
    esc(JSON.stringify(r.final, null, 2)) +
    "</pre></details>" +
    Object.entries(rounds)
      .map(
        ([n, a]) =>
          "<details " +
          (n === "1" ? "open" : "") +
          "><summary>" +
          n +
          "라운드</summary><pre>" +
          esc(a.join("\n")) +
          "</pre></details>",
      )
      .join("");
}
async function experiment() {
  const original = record.setup;
  const copy = JSON.parse($("setup").value);
  const opening = $("opening").value;
  const first = +$("seed").value,
    count = +$("count").value;
  if (
    !Number.isSafeInteger(first) ||
    !Number.isInteger(count) ||
    count < 1 ||
    count > 10000
  )
    throw Error("정수 시드와 반복 수 1~10000을 입력하세요");
  const ticket = ++running;
  $("run").disabled = true;
  $("stop").disabled = false;
  const results = [{}, {}];
  try {
    for (let i = 0; i < count; i += 20) {
      const n = Math.min(20, count - i);
      for (const j of [0, 1]) {
        const r = await api("/simulate", {
          setup: j ? copy : original,
          policy: { ...data.policies[mode], opening: j ? opening : "normal" },
          seed: first + i,
          count: n,
        });
        if (ticket !== running) return;
        for (const [k, v] of Object.entries(r.counts))
          results[j][k] = (results[j][k] || 0) + v;
      }
      $("live").innerHTML =
        '<progress max="' +
        count +
        '" value="' +
        (i + n) +
        '"></progress> ' +
        (i + n) +
        " / " +
        count +
        "<table><thead><tr><th>결과</th><th>원본</th><th>수정</th></tr></thead><tbody>" +
        Object.keys({ ...results[0], ...results[1] })
          .map(
            (k) =>
              "<tr><td>" +
              names[k] +
              "</td><td>" +
              (results[0][k] || 0) +
              "</td><td>" +
              (results[1][k] || 0) +
              "</td></tr>",
          )
          .join("") +
        "</tbody></table>";
    }
  } finally {
    if (ticket === running) cancel();
  }
}
async function init() {
  data = await api("/index");
  for (const r of data.rows) {
    if (r.variable.startsWith("3-10")) r.level = "3~5";
    if (r.group === "자원") r.enemyLevel = "혼합";
  }
  for (const [id, key] of Object.entries(axes)) {
    $(id).add(new Option("전체", ""));
    for (const v of [...new Set(data.rows.map((r) => r[key]))].sort(
      (a, b) => a - b,
    ))
      $(id).add(new Option(v, v));
    $(id).onchange = filter;
  }
  $("clear").onclick = () => {
    clearFilters();
    filter();
  };
  active = data.rows.find((r) => r.id === location.hash.slice(1));
  $("intro").textContent =
    fmt(data.rows.length) +
    "개 조건　/　시드 " +
    data.seeds[0] +
    "–" +
    data.seeds.at(-1) +
    "　/　일반 개전, 자동 강제　/　상한 500라운드";
  $("rev").textContent =
    (data.compared ? "비교 실행" : "기준 실행") +
    "　" +
    data.revision.slice(0, 7) +
    (data.dirty ? " + 로컬 변경" : "") +
    "　/　시트 v1 " +
    data.hash.slice(0, 8);
  options("group", {
    "": "전체 실험",
    ...Object.fromEntries(data.rows.map((r) => [r.group, r.group])),
  });
  options("ep", { "": "전체", 1: "1부", 2: "2부", 3: "3부" });
  $("ep").value = "";
  options("status", {
    "": "전체 결과",
    ...names,
    ...(data.compared ? { changed: "기준과 다름" } : {}),
  });
  $("query").oninput = filter;
  $("prev").onclick = () => {
    page--;
    draw();
    document.querySelector(".scroll").scrollTop = 0;
  };
  $("next").onclick = () => {
    page++;
    draw();
    document.querySelector(".scroll").scrollTop = 0;
  };
  $("list").onclick = jump;
  $("grid").onclick = jump;
  $("seeds").onclick = (e) => {
    if (e.target.dataset.index !== undefined)
      replay(+e.target.dataset.index).catch(
        (err) => ($("log").textContent = err.message),
      );
  };
  $("close").onclick = () => document.querySelector("dialog").close();
  $("reset").onclick = () => {
    cancel();
    reset();
  };
  $("run").onclick = () =>
    experiment().catch((err) => ($("live").textContent = err.message));
  $("stop").onclick = () => {
    cancel();
    $("live").append(" 중단됨");
  };
  for (const id of ["safe", "full"])
    $(id).onclick = () => {
      mode = id === "safe" ? "safety" : "finish";
      $("safe").classList.toggle("on", id === "safe");
      $("full").classList.toggle("on", id === "full");
      filter();
    };
  filter();
}
init().catch((e) => ($("intro").textContent = e.message));
