// Ajuda: menu com informativos, infrações, verificação, e "como funciona" das ferramentas.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'comum.dart';
import 'conta.dart' show TelaSuporte;
import 'eventos.dart' show TelaRegrasEventos;
import 'forum.dart' show TelaRegrasForum;
import 'radar_menu.dart' show TelaAjudaRadar;

const _tit = TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5);

class TelaAjuda extends StatelessWidget {
  const TelaAjuda({super.key});

  Widget _linha(String t, String sub, VoidCallback f, {IconData? ic}) => Column(children: [
        InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              if (ic != null) ...[Icon(ic, size: 20, color: suave), const SizedBox(width: 10)],
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 16.5)), Text(sub, style: const TextStyle(color: suave, fontSize: 12.5))])),
              const Icon(Icons.chevron_right, color: suave),
            ]),
          ),
        ),
        const Divider(height: 1, color: linha),
      ]);

  void _ir(BuildContext c, Widget t) => Navigator.push(c, MaterialPageRoute(builder: (_) => t));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('❓ AJUDA', style: _tit)),
        body: ListView(children: [
          _linha('INFORMATIVOS', 'Saiba tudo sobre o CL (clique aqui)', () => launchUrl(Uri.parse('https://comunidadeliberal.com.br/regras.html'), mode: LaunchMode.externalApplication), ic: Icons.info),
          _linha('Principais Infrações', 'O que faz um perfil ser expulso do CL?', () => _ir(context, const _TelaTexto('PRINCIPAIS INFRAÇÕES', _infracoes))),
          _linha('Como Verificar o Perfil', 'Regras e requisitos para a verificação...', () => _ir(context, const _TelaTexto('VERIFICAÇÃO DO PERFIL', _verificacao))),
          _linha('Assinatura e Tempo de Uso', 'Como funcionam os dias de acesso...', () => _ir(context, const _TelaTexto('ASSINATURA E TEMPO DE USO', _assinatura))),
          _linha('Usando o Radar', 'A ferramenta de geolocalização do CL...', () => _ir(context, const TelaAjudaRadar())),
          _linha('Usando o Fórum', 'Regras e como funcionam os tópicos...', () => _ir(context, const TelaRegrasForum())),
          _linha('Usando os Eventos', 'Como a lista e os destaques funcionam...', () => _ir(context, const TelaRegrasEventos())),
          _linha('Usando o Acesso Rápido', 'A maneira mais fácil de acessar o CL...', () => _ir(context, const _TelaTexto('ACESSO RÁPIDO', _acessoRapido))),
          _linha('Perguntas frequentes', 'Respostas rápidas no site (clique aqui)', () => launchUrl(Uri.parse('https://comunidadeliberal.com.br/suporte.html#faq'), mode: LaunchMode.externalApplication)),
          _linha('Falar com a Administração', 'Abra um atendimento...', () => _ir(context, const TelaSuporte())),
          const SizedBox(height: 24),
        ]),
      );
}

// Cada seção: [título, texto]; com um só item = título de grupo.
const _infracoes = [
  ['Abaixo, as principais infrações que causam expulsão da comunidade. Leia com atenção e denuncie qualquer irregularidade que encontrar.'],
  ['CONTEÚDO DA COMUNIDADE'],
  ['Print, gravação e compartilhamento', 'É proibido tirar print ou gravar a tela, e compartilhar fora da comunidade fotos, conversas ou a identidade de outros membros. Além de expulsão, pode ser crime.'],
  ['Exposição de conteúdo privado', 'É proibido expor a terceiros qualquer conteúdo privado: álbum privado, conversas, recados ou fotos de rosto.'],
  ['Uso abusivo do sistema', 'É proibido usar truques, robôs ou qualquer técnica para manipular curtidas, ranking, seguidores ou o funcionamento normal do app.'],
  ['FOTOS E VÍDEOS'],
  ['Foto falsa, copiada da internet ou de terceiros', 'Só publique fotos e vídeos seus. Foto copiada da internet ou de outra pessoa leva à expulsão.'],
  ['Fotos de terceiros em perfil de solteiro(a)', 'Os donos do perfil precisam aparecer nas fotos. Se aparecer outra pessoa, ela precisa ter concordado; na dúvida, esconda o rosto dela.'],
  ['CASAL OU SOLTEIRO(A)?'],
  ['Estado civil omitido', 'Pessoa que tem parceiro e cria perfil de solteiro(a) sem informar a realidade está fraudando a comunidade.'],
  ['Casal que se separou', 'Se o casal se separou, um dos parceiros não pode continuar usando o perfil como se ainda fosse casal. Avise a administração.'],
  ['Perfil de casal usado por uma pessoa só', 'As duas pessoas precisam saber do perfil, concordar com ele e passar pela verificação.'],
  ['OUTRAS'],
  ['Compartilhamento de acesso', 'Cada perfil é de uso exclusivo do seu dono. Não empreste login, senha nem código de acesso.'],
  ['Retorno material', 'É proibido usar a comunidade para negociar ou marcar encontros em troca de dinheiro, presentes ou qualquer vantagem. Nada de programas, venda de conteúdo ou pedido de Pix.'],
  ['Golpe, link suspeito e spam', 'Mensagens em massa, links suspeitos e golpes levam à expulsão. A administração nunca pede sua senha nem dinheiro.'],
  ['Menor de idade', 'Qualquer indício de menor de idade leva a banimento imediato e comunicação às autoridades.'],
  ['Insistência e grosseria', '"Não" é não. Insistir depois de uma recusa ou mandar foto íntima sem pedido gera advertência, e suspensão se repetir.'],
];

const _verificacao = [
  ['Para que serve', 'Todo perfil passa por verificação para ver e ser visto. Isso protege contra perfil falso e garante que todos são maiores de idade.'],
  ['Como funciona', 'Você recebe um código de 6 letras e números. Envie uma selfie segurando um papel com o código escrito à mão (casal: os dois na mesma foto) e uma foto do documento com foto de cada pessoa.'],
  ['O que acontece depois', 'A administração analisa. Depois da análise, as fotos de documento são apagadas e não ficam no perfil. Quando for aprovado, o app libera sozinho.'],
  ['Foi recusada?', 'O app mostra o motivo. É só refazer o envio seguindo o que foi pedido.'],
];

const _assinatura = [
  ['Membro novo', 'Todo membro novo ganha 7 dias de acesso completo, contados a partir da aprovação da verificação.'],
  ['Depois dos 7 dias', 'Perfil verificado sem assinatura usa a comunidade por 5 minutos por dia. Assinantes usam sem limite.'],
  ['Cada compra soma dias', 'Os dias comprados são somados ao seu acesso e contam em dias corridos.'],
  ['Eventos', 'Para criar eventos é preciso ter mais de 10 seguidores. Agenda e Viagem podem ser criadas por qualquer membro.'],
];

const _acessoRapido = [
  ['O QUE É O ACESSO RÁPIDO?', 'É um código de 4 números que destranca o app sem digitar e-mail e senha, depois de um tempo sem uso.'],
  ['COMO FUNCIONA?', 'Cadastre os seus aparelhos e crie um código de 4 números. Ao abrir o app em um aparelho cadastrado, basta digitar o código. É o mesmo código em todos os seus aparelhos.'],
  ['UM CÓDIGO POR PERFIL', 'O código é único do perfil, não um para cada aparelho. Se trocar, o novo vale em todos os seus aparelhos.'],
  ['SEGURANÇA', 'Em "Acesso Rápido" você vê os aparelhos cadastrados e pode apagar qualquer um. Perdeu o celular? Apague o aparelho e troque a senha em "Trocar Senha".'],
  ['ONDE ENCONTRAR', 'Menu ☰, Configurações, Acesso Rápido (código).'],
];

class _TelaTexto extends StatelessWidget {
  final String titulo;
  final List<List<String>> secoes;
  const _TelaTexto(this.titulo, this.secoes);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(titulo, style: _tit)),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
          for (final s in secoes)
            if (s.length == 1)
              Padding(padding: const EdgeInsets.only(top: 22, bottom: 2), child: Text(s[0], style: TextStyle(color: s[0] == s[0].toUpperCase() ? ouro : suave, fontWeight: s[0] == s[0].toUpperCase() ? FontWeight.w800 : FontWeight.w500, fontSize: s[0] == s[0].toUpperCase() ? 13.5 : 14.5, height: 1.4)))
            else ...[
              Padding(padding: const EdgeInsets.only(top: 16, bottom: 4), child: Text(s[0], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
              Text(s[1], style: const TextStyle(color: suave, fontSize: 14.5, height: 1.4)),
            ],
          const Padding(padding: EdgeInsets.only(top: 24), child: Text('FIM', textAlign: TextAlign.center, style: TextStyle(color: suave, fontWeight: FontWeight.w700))),
        ]),
      );
}
