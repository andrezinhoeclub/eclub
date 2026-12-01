// brinde.js — v1.0 — Brinde do check-in (só em casas parceiras)
//   BRINDE.depoisDoCheckin(lugar) → se a casa for parceira e o brinde estiver valendo, abre o cupom com o prazo
//   BRINDE.selo(lugar, caixa)      → selo "Casa parceira" + regra do brinde + atalho do painel (equipe da casa)
(function () {
  'use strict';
  const { sb, toast } = window.BASE;
  const el = (tag, cls, texto) => { const e = document.createElement(tag); if (cls) e.className = cls; if (texto != null) e.textContent = texto; return e; };
  const DIAS = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
  const hhmm = (t) => (t || '').slice(0, 5).replace(':00', 'h').replace(':', 'h');
  const hora = (d) => new Date(d).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });

  function css() {
    if (document.getElementById('css-brinde')) return;
    const s = document.createElement('style'); s.id = 'css-brinde';
    s.textContent = '.bz-fundo{position:fixed;inset:0;z-index:90;background:rgba(0,0,0,.78);display:flex;align-items:center;justify-content:center;padding:16px;overflow:auto}' +
      '.bz-cupom{width:100%;max-width:420px;border-radius:18px;padding:22px 18px;text-align:center;background:radial-gradient(ellipse at 50% 0,#3a2b14,#15120e 70%);border:1.5px dashed var(--marca);position:relative;color:var(--texto)}' +
      '.bz-cupom .ic{font-size:3rem}.bz-cupom h2{margin:6px 0 2px;font-size:1.45rem}.bz-cupom .tit{font-weight:700;color:var(--marca2)}' +
      '.bz-cupom .casa{color:var(--suave);font-size:.9rem}.bz-cupom .cod{margin:16px auto 6px;padding:10px 0;border:2px dashed var(--marca);border-radius:12px;font:800 2.1rem/1 Inter,monospace;letter-spacing:.25em;color:var(--marca)}' +
      '.bz-cupom .val{font-size:.84rem;color:var(--suave)}.bz-cupom .rel{display:inline-block;margin-top:12px;font:800 1rem Inter,sans-serif;color:#1a1408;background:var(--ouro-foil);padding:8px 14px;border-radius:999px}' +
      '.bz-cupom .rel.venceu{background:var(--cartao2);color:var(--suave);border:1px solid var(--linha)}.bz-cupom .rel.ok{background:#123222;color:#9be7bf;border:1px solid #1e5236}' +
      '.bz-cupom .fechar{margin-top:16px}' +
      '.bz-selo{margin:10px 0;padding:12px 14px;border-radius:12px;background:#221c12;border:1px solid var(--marca)}.bz-selo b{color:var(--marca)}.bz-selo small{display:block;color:var(--suave);margin-top:4px;line-height:1.45}';
    document.head.appendChild(s);
  }

  function abrirCupom(b) {
    css();
    const velho = document.querySelector('.bz-fundo'); if (velho) velho.remove();
    const f = el('div', 'bz-fundo'); const c = el('div', 'bz-cupom');
    c.append(el('div', 'ic', b.icone || '🎁'), el('h2', null, 'Você ganhou um brinde!'), el('div', 'tit', b.titulo), el('div', 'casa', b.lugar_nome));
    c.appendChild(el('div', 'cod', b.codigo));
    const v = el('div', 'val'); v.innerHTML = 'Mostre esta tela na <b></b> para retirar · uma vez por pessoa'; v.querySelector('b').textContent = (b.onde || 'recepção').toLowerCase();
    c.appendChild(v);
    const rel = el('div', 'rel'); c.appendChild(rel);
    c.appendChild(el('div', 'val', 'Check-in às ' + hora(b.criado_em) + ' · retire até ' + hora(b.expira_em)));
    const bt = el('button', 'btn secundario fechar', 'Fechar'); bt.type = 'button'; c.appendChild(bt);
    f.appendChild(c); document.body.appendChild(f);
    // relógio acertado com o servidor (o horário do celular pode estar errado)
    const dif = new Date(b.agora).getTime() - Date.now();
    let estado = b, vez = 0;
    const tique = async () => {
      if (!document.body.contains(f)) { clearInterval(t); return; }
      if (estado.entregue_em) { rel.className = 'rel ok'; rel.textContent = '✓ Brinde entregue às ' + hora(estado.entregue_em); return; }
      const falta = new Date(estado.expira_em).getTime() - (Date.now() + dif);
      if (falta <= 0) { rel.className = 'rel venceu'; rel.textContent = '⌛ O prazo para retirar venceu'; return; }
      const m = Math.floor(falta / 60000), s = Math.floor((falta % 60000) / 1000);
      rel.className = 'rel'; rel.textContent = '⏱ Faltam ' + m + ':' + String(s).padStart(2, '0') + ' min para retirar';
      if (++vez % 15 === 0) {   // a cada 15 s confere se a recepção já entregou
        const { data } = await sb.rpc('meu_brinde_checkin', { p_lugar: b.lugar_id });
        if (data && data[0]) estado = Object.assign({}, b, data[0]);
      }
    };
    const t = setInterval(tique, 1000); tique();
    bt.addEventListener('click', () => { clearInterval(t); f.remove(); });
  }

  async function depoisDoCheckin(lugar) {
    try {
      const { data, error } = await sb.rpc('meu_brinde_checkin', { p_lugar: lugar });
      if (error || !data || !data[0]) return false;
      try { navigator.vibrate && navigator.vibrate([80, 60, 80]); } catch (e) {}
      abrirCupom(Object.assign({ lugar_id: lugar }, data[0]));
      return true;
    } catch (e) { return false; }
  }

  async function selo(lugar, caixa) {
    try {
      const { data } = await sb.rpc('lugar_brinde_info', { p_lugar: lugar });
      const i = data && data[0];
      if (!i || !i.parceira) return;
      css();
      const d = el('div', 'bz-selo');
      d.appendChild(el('b', null, '🤝 Casa parceira da Comunidade'));
      if (i.ativo) {
        const dias = (i.dias || []).slice().sort().map(n => DIAS[n]).join(', ');
        d.appendChild(el('small', null, (i.icone || '🎁') + ' Check-in aqui = brinde: ' + i.titulo + ' (' + dias + ', ' + hhmm(i.hora_ini) + ' às ' + hhmm(i.hora_fim) +
          '). Retire na ' + (i.onde || 'recepção').toLowerCase() + ' em até ' + i.prazo_min + ' min depois do check-in.'));
        const ver = el('a', 'btn secundario', '🎁 Ver meu brinde de hoje'); ver.href = '#'; ver.style.cssText = 'display:block;margin-top:10px;text-align:center;text-decoration:none';
        ver.addEventListener('click', async (e) => { e.preventDefault(); if (!await depoisDoCheckin(lugar)) toast('Você ainda não tem brinde hoje aqui. Faça check-in no horário do brinde.'); });
        d.appendChild(ver);
      }
      if (i.sou_da_casa) {
        const p = el('a', 'btn', '🏠 Painel da casa (check-ins e brindes)'); p.href = 'casa.html?id=' + lugar; p.style.cssText = 'display:block;margin-top:10px;text-align:center;text-decoration:none';
        d.appendChild(p);
      }
      caixa.prepend(d);
    } catch (e) { /* sem selo */ }
  }

  window.BRINDE = { depoisDoCheckin, selo, abrirCupom };
})();
