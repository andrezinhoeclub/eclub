// casa.js — v1.0 — Painel da casa parceira: check-ins da noite, entregar brinde e configurar o brinde
(async function () {
  'use strict';
  const { sb, $, msg, moldura, exigirMembro, toast } = window.BASE;
  const { perfil: eu, assinatura } = await exigirMembro();
  moldura(eu, assinatura, '');
  const el = (tag, cls, texto) => { const e = document.createElement(tag); if (cls) e.className = cls; if (texto != null) e.textContent = texto; return e; };
  const hora = (d) => new Date(d).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
  const TIPO = { casal: '💑', solteira: '💃', solteiro: '🕺' };
  const NOME_TIPO = { casal: 'Casal', solteira: 'Solteira', solteiro: 'Solteiro' };

  const { data: casas } = await sb.rpc('minhas_casas');
  $('carregando').classList.add('oculto');
  if (!casas || !casas.length) { $('negado').classList.remove('oculto'); return; }
  $('tela').classList.remove('oculto');
  const pedido = Number(new URLSearchParams(location.search).get('id'));
  let casa = casas.find(c => c.id === pedido) || casas[0];
  if (casas.length > 1) {
    $('trocaCasa').classList.remove('oculto');
    casas.forEach(c => { const o = el('option', null, c.nome + (c.cidade ? ' · ' + c.cidade : '')); o.value = c.id; $('selCasa').appendChild(o); });
    $('selCasa').value = casa.id;
    $('selCasa').addEventListener('change', () => { location.href = 'casa.html?id=' + $('selCasa').value; });
  }
  $('titulo').textContent = casa.nome + ' · Check-ins de hoje';

  // ---------- Lista da noite ----------
  let vistos = null, dif = 0, ultimo = [], avisar = true;
  function bip() {
    try { navigator.vibrate && navigator.vibrate([120, 80, 120]); } catch (e) {}
    try {
      const ac = new (window.AudioContext || window.webkitAudioContext)(); const o = ac.createOscillator(); const g = ac.createGain();
      o.frequency.value = 880; o.connect(g); g.connect(ac.destination); g.gain.value = 0.15; o.start(); o.stop(ac.currentTime + 0.25);
    } catch (e) {}
  }
  function pintar() {
    const t = $('busca').value.trim().toUpperCase().replace(/^CL-?/, '');
    const box = $('lista'); box.innerHTML = '';
    const agora = Date.now() + dif;
    const itens = ultimo.filter(b => !t || b.codigo.replace('CL-', '').includes(t));
    if (!itens.length) { box.appendChild(el('p', 'suave', t ? 'Nenhum brinde com esse código hoje.' : 'Ninguém ganhou brinde nesta noite ainda.')).style.padding = '14px'; }
    itens.forEach(b => {
      const it = el('div', 'it');
      const tx = el('div', 'tx');
      const falta = new Date(b.expira_em).getTime() - agora;
      const sub = (NOME_TIPO[b.tipo] || '') + ' · check-in ' + hora(b.criado_em) +
        (!b.entregue_em && falta > 0 ? ' · ⏱ faltam ' + Math.max(1, Math.ceil(falta / 60000)) + ' min' : '');
      tx.append(el('b', null, b.apelido), el('small', null, sub), el('span', 'cod', b.codigo));
      let bt;
      if (b.entregue_em) { bt = el('button', 'feito', '✓ Entregue ' + hora(b.entregue_em)); bt.disabled = true; bt.title = b.entregue_por_apelido ? 'por ' + b.entregue_por_apelido : ''; }
      else if (falta <= 0) { bt = el('button', 'venceu', '⌛ Prazo vencido'); bt.disabled = true; }
      else {
        bt = el('button', null, (b.icone || '🎁') + ' Entregar'); bt.type = 'button';
        bt.addEventListener('click', async () => {
          bt.disabled = true;
          const { data, error } = await sb.rpc('casa_entregar', { p_brinde: b.id });
          if (error) { toast(error.message); bt.disabled = false; return; }
          toast(data + ' — ' + b.apelido); carregar();
        });
      }
      it.append(el('div', 'av', TIPO[b.tipo] || '🎁'), tx, bt);
      box.appendChild(it);
    });
    $('nEntregue').textContent = ultimo.filter(b => b.entregue_em).length;
    $('nPrazo').textContent = ultimo.filter(b => !b.entregue_em && new Date(b.expira_em).getTime() > agora).length;
  }
  async function carregar() {
    const [{ data, error }, { data: n }] = await Promise.all([
      sb.rpc('casa_painel', { p_lugar: casa.id }), sb.rpc('casa_checkins_noite', { p_lugar: casa.id })]);
    if (error) { $('lista').textContent = 'Erro: ' + error.message; return; }
    ultimo = data || [];
    if (ultimo[0]) dif = new Date(ultimo[0].agora).getTime() - Date.now();
    $('nCheck').textContent = n || 0;
    // aviso de brinde novo (desde a última olhada)
    if (vistos) {
      const novos = ultimo.filter(b => !vistos.has(b.id));
      if (novos.length) {
        const b = novos[0];
        $('aviso').classList.remove('oculto');
        $('avisoTit').textContent = 'Novo check-in em ' + casa.nome;
        $('avisoTxt').textContent = b.apelido + ' fez check-in às ' + hora(b.criado_em) + ' · brinde ' + b.codigo + (novos.length > 1 ? ' (+' + (novos.length - 1) + ')' : '');
        if (avisar) bip();
      }
    }
    vistos = new Set(ultimo.map(b => b.id));
    pintar();
  }
  $('busca').addEventListener('input', pintar);
  await carregar();
  setInterval(carregar, 15000);   // atualiza sozinho a cada 15 s
  setInterval(pintar, 30000);     // recalcula os minutos que faltam

  // ---------- Configuração do brinde ----------
  const chips = (caixa, opcoes, multi) => {
    $(caixa).innerHTML = '';
    opcoes.forEach(([v, t]) => { const s = el('span', null, t); s.dataset.v = v; $(caixa).appendChild(s);
      s.addEventListener('click', () => { if (!multi) $(caixa).querySelectorAll('span').forEach(x => x.classList.remove('sel')); s.classList.toggle('sel', multi ? !s.classList.contains('sel') : true); }); });
  };
  const marcar = (caixa, valores) => $(caixa).querySelectorAll('span').forEach(s => s.classList.toggle('sel', valores.map(String).includes(s.dataset.v)));
  const lidos = (caixa) => [...$(caixa).querySelectorAll('span.sel')].map(s => s.dataset.v);
  chips('cIcone', ['🎁', '🍹', '🍺', '🥂', '🍾', '🎟️'].map(i => [i, i]));
  chips('cDias', ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'].map((d, i) => [i, d]), true);
  chips('cPrazo', [[10, '10 min'], [15, '15 min'], [30, '30 min'], [60, '1 hora']]);
  chips('cOnde', ['Recepção', 'Bar', 'Caixa'].map(o => [o, o]));

  const { data: inf } = await sb.rpc('lugar_brinde_info', { p_lugar: casa.id });
  const i = (inf && inf[0]) || {};
  $('cAtivo').checked = !!i.ativo;
  $('cTitulo').value = i.titulo || 'Coquetel de boas-vindas';
  marcar('cIcone', [i.icone || '🎁']);
  marcar('cDias', i.dias || [4, 5, 6]);
  $('cIni').value = (i.hora_ini || '22:00').slice(0, 5); $('cFim').value = (i.hora_fim || '04:00').slice(0, 5);
  marcar('cPrazo', [i.prazo_min || 15]);
  marcar('cOnde', [i.onde || 'Recepção']);
  $('cLimite').value = i.limite_noite || '';
  $('cAvisar').checked = i.avisar !== false; avisar = $('cAvisar').checked;
  $('cAvisar').addEventListener('change', () => { avisar = $('cAvisar').checked; });

  $('cSalvar').addEventListener('click', async () => {
    const titulo = $('cTitulo').value.trim();
    if (titulo.length < 2) { msg('mConfig', 'erro', 'Escreva o que o membro ganha.'); return; }
    const dias = lidos('cDias').map(Number);
    if (!dias.length) { msg('mConfig', 'erro', 'Marque pelo menos um dia.'); return; }
    if (!$('cIni').value || !$('cFim').value) { msg('mConfig', 'erro', 'Preencha o horário.'); return; }
    const lim = parseInt($('cLimite').value, 10);
    $('cSalvar').disabled = true;
    const { error } = await sb.rpc('casa_salvar_brinde', { p_lugar: casa.id, p_ativo: $('cAtivo').checked, p_titulo: titulo,
      p_icone: lidos('cIcone')[0] || '🎁', p_dias: dias, p_hora_ini: $('cIni').value, p_hora_fim: $('cFim').value,
      p_prazo_min: Number(lidos('cPrazo')[0] || 15), p_onde: lidos('cOnde')[0] || 'Recepção', p_limite_noite: lim > 0 ? lim : null, p_avisar: $('cAvisar').checked });
    $('cSalvar').disabled = false;
    msg('mConfig', error ? 'erro' : 'ok', error ? error.message : 'Brinde salvo ✓' + ($('cAtivo').checked ? '' : ' (está desligado)'));
  });

  // ---------- Equipe ----------
  const ehAdmin = !!(assinatura && assinatura.admin);
  $('equipeAdm').classList.toggle('oculto', !ehAdmin);
  async function carregarEquipe() {
    const { data } = await sb.rpc('casa_equipe', { p_lugar: casa.id });
    const box = $('equipe'); box.innerHTML = '';
    if (!data || !data.length) { box.appendChild(el('p', 'suave', 'Ninguém da equipe ainda.')); return; }
    data.forEach(m => {
      const d = el('div', 'pessoa'); const a = el('a', null, m.apelido + ' · nº ' + m.numero); a.href = 'perfil.html?id=' + encodeURIComponent(m.membro);
      const info = el('div'); info.appendChild(a); d.appendChild(info);
      if (ehAdmin) {
        const bs = el('div', 'botoes'); const b = el('button', 'nao', 'Tirar'); b.type = 'button';
        b.addEventListener('click', async () => { const { error } = await sb.rpc('admin_equipe_casa', { p_lugar: casa.id, p_numero: m.numero, p_incluir: false }); toast(error ? error.message : 'Removido da equipe ✓'); carregarEquipe(); });
        bs.appendChild(b); d.appendChild(bs);
      }
      box.appendChild(d);
    });
  }
  $('eIncluir').addEventListener('click', async () => {
    const n = parseInt($('eNumero').value.replace(/\D/g, ''), 10);
    if (!n) { msg('mEquipe', 'erro', 'Digite o nº do membro.'); return; }
    const { data, error } = await sb.rpc('admin_equipe_casa', { p_lugar: casa.id, p_numero: n, p_incluir: true });
    msg('mEquipe', error ? 'erro' : 'ok', error ? error.message : data + ' agora é da equipe ✓');
    if (!error) { $('eNumero').value = ''; carregarEquipe(); }
  });
  carregarEquipe();
})();
