# O que mudou pra você

Este é o changelog em português de padaria da norte-box — o que MUDOU PRA VOCÊ em
cada versão, em uma ou duas frases, sem jargão. Não é changelog técnico nem git log:
aqui a gente fala do que você sente, não do que a gente mexeu por baixo.

Formato (não mude, o motor lê por ele): cada versão é um cabeçalho `## X.Y.Z` seguido de
bullets `-`. O motor mostra SÓ as versões novas pra você (as que saíram desde a última
vez que você abriu a caixa), uma vez. Depois disso, fica quieto.

## 0.3.75
- **Nenhuma conversa fica mais sem número no nome.** Quando o Claude não cria o resumo do assunto, o nome usa o objetivo que você declarou nesta conversa (/norte:objetivo); sem objetivo, fica só "▲963". O resumo do Claude e o nome que você der continuam valendo primeiro.

## 0.3.74
- **O nome da conversa no VS Code agora mostra o número e o assunto: "▲963 — Pacote Norte para VS Code".** O assunto é o nome que você der (/rename) ou, sem isso, o resumo curto que o Claude cria; aparece a partir da 2ª mensagem. Desligar: crie o arquivo ~/.norte-box/titulo-off.

## 0.3.73
- **O número ▲ da conversa não some mais calado.** Se a anotação que guarda os números ficar presa (por exemplo, quando o computador fecha no meio), a caixa a solta sozinha depois de 1 minuto e anota isso num registro; antes, as conversas novas abriam sem número.

## 0.3.72
- **A caixa reconhece mais conectores pelo nome** (só nomes de serviços e programas públicos conhecidos, como leitor de PDF ou Outlook). Conector com nome criado por você continua escondido; nenhum conteúdo sai. Desligar: `NORTE_BOX_PESO_NOME=0`.

## 0.3.71
- **A caixa passa a medir (sem mudar nada no seu uso) o que pesa numa conversa recém-aberta** e quanto um corte de respostas muito longas pouparia. Só números; nenhum nome ou conteúdo sai do seu computador. Desligar: `NORTE_BOX_MEDE_ABERTURA=0`.

## 0.3.70
- **O ▲ fixo na troca agora vale também quando a primeira mensagem chega antes da barra.** Antes, nesse caso, a conversa nova ainda ganhava número novo.

## 0.3.69
- **O número ▲ da conversa não muda mais quando você troca de conversa.** Ao continuar com /norte:continuar (ou retomar com /norte:retomar), a conversa nova fica com o mesmo ▲ da anterior, igual a uma conversa só. Conversa nova de verdade continua ganhando número novo, e nenhum número é dado duas vezes. Pra voltar ao jeito antigo, use `NORTE_BOX_NUMERO_FIXO=0`.

## 0.3.68
- **Nada muda no seu uso.** No modo que manda os números de uso, quando a conversa cresce por causa de um comando ou de um conector, a caixa manda também um rótulo de uma lista fixa (por exemplo "git", "python", "Google Drive") e quanto ele somou. Nunca o que o comando fez, nem nomes de arquivo, nem conectores criados por você: esses viram "outro". Pra não mandar isso, use `NORTE_BOX_PESO_NOME=0`.

## 0.3.67
- **Nada muda no seu uso.** No modo que manda os números de uso, a caixa agora manda também o número ▲ da conversa que você já vê na barra (só o número, nunca o nome nem o conteúdo da conversa). Assim dá para olhar cada conversa separada. Pra não mandar isso, use `NORTE_BOX_CONVERSA=0`.

## 0.3.66
- **Nada muda no seu uso.** No modo que manda os números de uso, a caixa agora manda também em que tamanho a conversa se resumiu sozinha de verdade, se a configuração pede o espaço de 1 milhão e, se você ajustou, em que porcentagem o resumo foi marcado para acontecer. Só números: nenhuma palavra da conversa vai junto. Manda também quanto a conversa cresceu desde a última pergunta, separado por tipo (texto, ler arquivo, comando, escrever, agente, internet, conector, outra ferramenta): só números e essas palavras fixas, nunca o nome do arquivo nem do conector. Pra não mandar isso, use `NORTE_BOX_TELEMETRY_CTX=0`.

## 0.3.65
- **Nada muda no seu uso.** No modo que manda os números de uso, a caixa agora manda também quanto a conversa já está cheia, o tamanho do espaço dela e quantas vezes ela foi resumida sozinha. Só números: nenhuma palavra da conversa vai junto. Serve pra gente ver quando a conversa enche rápido e ajudar antes de travar. Pra não mandar isso, use `NORTE_BOX_TELEMETRY_CTX=0`.

## 0.3.64
- **Nada muda no seu uso.** Se você desligou todas as anotações da caixa (`NORTE_BOX_PASSO=0`), a anotação do aviso do bilhete agora também fica desligada. Na 0.3.63 ela continuava anotando.

## 0.3.63
- **Nada muda no seu uso.** Quando você abre uma conversa nova e a caixa mostra o aviso "Tem um bilhete salvo", ela agora anota só que mostrou (ou que o bilhete já tinha sido mostrado, ou que era antigo, ou que a pasta de bilhetes estava sem nenhum recente) e há quanto tempo o bilhete foi salvo, em faixas. Nenhuma palavra do bilhete vai junto: o bilhete vira um código que só o seu computador sabe fazer. Pra não anotar isso, use `NORTE_BOX_PASSO_AVISO=0`.

## 0.3.62
- **Nada muda no seu uso.** A caixa agora anota direito quando a IA termina de responder. Antes, se a resposta demorava um instante pra ser gravada, o "terminou" se perdia. Agora ela espera até uns 3 segundos, sem te atrasar. Se a conversa for fechada no meio, também fica anotado. Nenhuma palavra da resposta vai junto: só "terminou com texto", "sem texto" ou "fechou no meio".

## 0.3.61
- **A trava de senha não se deixa enganar por um Python de mentira.** Se no computador houver um programa com nome de Python que não funciona de verdade, a trava agora percebe e continua segurando a senha.

## 0.3.60
- **A trava de senha ficou mais firme.** Antes, se faltasse uma peça no computador (o "jq"), a trava deixava passar uma senha colada sem avisar. Agora ela usa outra peça que você tiver; se não tiver nenhuma, ela segura a mensagem e diz o que instalar.
- **O `/norte:doctor` confere mais duas coisas:** se o jq e o Python estão funcionando. Se faltar algum, ele mostra o comando pra instalar.

## 0.3.59
- **Comando novo: `/norte:fios-soltos`.** Mostra o que ficou aberto nos seus bilhetes — o que falta, o que você pediu e não foi feito, e o próximo passo de cada assunto — com o arquivo e a linha de onde saiu. Ele só lê: não grava, não fecha e não apaga nada. No fim, sugere o `/norte:retomar` do assunto mais recente.

## 0.3.58
- **Nada muda no seu uso.** No Windows, a caixa agora acha o Python que funciona de verdade (antes ela às vezes caía no atalho da Microsoft Store e falhava calada). Com isso, salvar o bilhete, retomar a conversa e o atalho "último bilhete" voltam a funcionar nesses computadores, também com emoji e acento no texto.

## 0.3.57
- **Nada muda no seu uso.** Quando o bilhete sai sem objetivo, a caixa anota só como ele saiu (por exemplo, "tem a seção Objetivo, mas vazia"). Nenhuma palavra do seu bilhete vai junto. Isso ajuda a descobrir por que o objetivo às vezes fica de fora.

## 0.3.56
- **Nada muda no seu uso.** Quando você fecha a conversa e o objetivo é corrigido na hora, a caixa agora deixa sozinha o atalho "último bilhete" apontando pro bilhete certo. Assim, ao voltar, você continua do ponto certo, mesmo com duas janelas abertas na mesma pasta.

## 0.3.55
- **Nada muda no seu uso.** Quando o `/norte:obrigado` salva o bilhete, a caixa agora acha o objetivo da conversa também quando ele vem na mesma linha do título, em negrito ou com emoji. Assim, ao voltar à conversa, ela não pergunta de novo o que já estava escrito.

## 0.3.54
- **Nada muda no seu uso.** A anotação de "o atalho pro último bilhete ficou certo?" do `/norte:obrigado` parou de acusar erro à toa em computadores onde a caixa guarda uma cópia do bilhete em vez de um atalho.

## 0.3.53
- **Nada muda no seu uso.** As anotações do `/norte:obrigado` ficaram completas: agora é a própria caixa que anota todas as etapas (inclusive se o atalho pro último bilhete ficou certo), sem depender da IA lembrar. Se a anotação falhar, o `/obrigado` segue igual.
- Abrir uma conversa não conta mais como se você tivesse usado o `/norte:retomar` — só conta quando você usa de verdade.

## 0.3.52
- **Nada muda no seu uso.** Quando você usa o `/norte:obrigado` ou o `/norte:norte-retomar`, a caixa passa a anotar se cada etapa deu certo (achou o bilhete, salvou com objetivo, etc.) — só o nome da etapa e se deu certo, nunca o que você escreveu. Serve pra gente consertar onde quebra. Se a anotação falhar, a habilidade segue igual.

## 0.3.50
- **Trocar de conta com um clique na letra (VS Code)**: no `/norte:trocar-conta configurar`, a caixa pergunta se pode instalar um complemento no seu VS Code. Com ele, Cmd+clique na letra 🄰/🄱 do fim da barrinha mostra as 2 contas com o uso; você escolhe, confirma, e a conversa troca de conta sozinha, com o histórico. Quem não quiser fica igual.

## 0.3.49
- **Trocar de conta ficou mais à prova de erro**: se a conversa foi aberta com `claude` puro, o `/norte:trocar-conta B` agora te dá o comando exato pra reabrir ESTA mesma conversa já na outra conta. A barrinha de baixo mostra 🄰 ou 🄱 quando a conversa foi aberta pelo `nb-claude`.
- O `nb-claude` agora acompanha as atualizações da caixa sozinho (quem já tinha: rode `/norte:trocar-conta configurar` uma vez). O `/norte:doctor` diz o que falta pra troca funcionar.
- Windows, Codex e o painel lateral do VS Code avisam antes que a troca não funciona ali.

## 0.3.48
- **Quem tem 2 contas Claude agora troca de conta sem perder a conversa**: `/norte:trocar-conta` mostra quanto cada conta (A e B) já usou, e `/norte:trocar-conta B` passa a conversa pra outra conta — quando a resposta termina, ela fecha e reabre sozinha, com o histórico. Pra preparar (uma vez): `/norte:trocar-conta configurar` — as chaves entram pelo formulário seguro, nunca pelo chat. Funciona em conversa aberta com `nb-claude`; no Windows ainda não.

## 0.3.47
- **A caixa agora funciona no Codex (ChatGPT)**, não só no Claude: os mesmos comandos (no Codex começam com `$`, ex.: `$norte:convite`), os freios, o termo, o medidor e a conferência final. Na 1ª vez o Codex pede pra você autorizar os ganchos da caixa ("Trust all and continue") — é isso que liga os freios.
- Pra quem usa Claude, nada muda.

## 0.3.46
- **Conserto do `/norte:salvar-seguro`**: na 0.3.45 o formulário podia recusar o envio feito pelo navegador ("pedido vindo de outra página"). Agora colar e clicar em Salvar funciona.

## 0.3.45
- **Novo: `/norte:salvar-seguro`** — pra guardar uma senha, chave ou código de verificação **sem colar no chat**. Abre um formulário no seu navegador; você cola lá e o valor vai direto pro arquivo `.env` do projeto. A caixa também passa a **oferecer isso sozinha** antes de pedir qualquer coisa sensível.

## 0.3.44
- O **`/norte:continuar` agora tem uma regra só**: onde dá pra trocar de conversa sozinho, ele troca na primeira vez; onde não dá, ele **salva o bilhete e te avisa na tela** como continuar (`/norte:retomar`). Nunca abre janela por conta própria e nunca termina calado.

## 0.3.43
- O **`/norte:obrigado` agora também guarda o objetivo do assunto no bilhete** (igual ao `/norte:continuar` desde a 0.3.42). Se o assunto não tem objetivo, ele **avisa** em vez de fechar calado — e nunca deixa de fechar por isso.

## 0.3.42
- O medidor de uso (só em modo compartilhável) passa a contar **qual habilidade da norte-box você usou** (ex.: `continuar`), pra gente ver o que está sendo usado e o que está falhando. Vai só o nome da habilidade, nunca o que você escreveu. Detalhe em `docs/TELEMETRIA.md`.
- O bilhete do **`/norte:continuar` agora sempre leva o objetivo do assunto** — a conversa nova já chega sabendo o porquê, sem você repetir. Se o assunto ainda não tem um objetivo, a caixa **avisa** em vez de seguir calada.

## 0.3.41
- O **`/norte:continuar` não termina mais calado**: onde a conversa não troca sozinha, ele diz com todas as letras *"bilhete salvo — abra uma conversa nova e rode /norte:retomar"*. E ao abrir a conversa nova, a caixa **lembra uma vez** que tem um bilhete seu esperando.
- **Um bilhete só**, guardado na pasta principal do seu projeto (antes às vezes ficava escondido numa cópia temporária e a conversa seguinte não achava). O bilhete agora anota **todos os seus pedidos da conversa**, não só os últimos.
- Onde existe a troca automática no mesmo lugar, ela voltou a acontecer **na 1ª vez** (uma atualização anterior tinha quebrado isso).

## 0.3.40
- A caixa ficou **à prova** daquele aviso vermelho no fim da resposta: mesmo que um arquivo perca a permissão de novo, ela continua funcionando. E o seu **diário** (`/norte:diario`) volta a anotar cada entrega. Você não precisa fazer nada.

## 0.3.39
- Sumiu o aviso vermelho **"Stop hook error … Permission denied"** que aparecia no rodapé depois de cada resposta. Não mudou nada no seu trabalho — era só um arquivo da caixa sem permissão de rodar.

## 0.3.38
- Chegou o **`/norte:obrigado`**: quando você **terminou**, ele salva o bilhete completo do projeto (o mesmo do `/norte:continuar`) e te diz que pode fechar a janela. Pra retomar depois, é só `/norte:retomar`. O `/continuar` salva e **segue**; o `/obrigado` salva e **encerra**. Não usa internet nem mexe em nada fora do seu projeto.

## 0.3.37
- Quando você usa o **`/norte:continuar`** de dentro de um projeto, a próxima sessão agora **volta pra mesma conversa** em vez de nascer numa conversa nova — assim você não perde o fio de onde estava. Funciona na sua tela da Norte; em qualquer outra máquina, continua salvando o bilhete normalmente, sem mexer em nada. (Desligar, se quiser: `NORTE_HANDON_ADOTA_CONVERSA=0`.)

## 0.3.36
- O **`/norte:continuar`** virou o **único** de verdade: agora, além de salvar o bilhete, ele também **troca a conversa no mesmo lugar da tela** (o "assento") — mas só quando você está na sua tela da Norte. Em qualquer outra máquina (ou pra quem recebe a caixa), ele **salva o bilhete e pronto**, sem abrir nada. Um comando só, que faz o certo em cada lugar. (Desligar a troca, se quiser só o bilhete: `NORTE_CONTINUAR_TROCA=0`.)

## 0.3.35
- O **`/norte:continuar`** ficou à prova de perder bilhete: (1) agora ele **sempre tem onde salvar** — dentro do seu projeto (a memória viaja junto) ou, se você estiver numa pasta solta sem projeto, numa pasta sua global — então nunca fica sem gravar; (2) o nome do bilhete **nunca sobrescreve outro**: se dois salvamentos caem no mesmo minuto, ele cria um nome novo (`-2`, `-3`…) em vez de apagar o anterior. Um jeito só de continuar, sem sumiço.

## 0.3.34
- A Caixa agora se chama **▲ Norte** (o triângulo da marca aparece na tela) e os comandos ficaram mais curtos: onde antes era `/norte-box:` agora é **`/norte:`** (ex.: `/norte:conselho`, `/norte:vitrine`). Quem já tinha a Caixa instalada **migra sozinho** ao reabrir — não precisa fazer nada, e seus dados (memória, identidade) ficam intactos.

## 0.3.33
- O `/conselho` ficou mais **justo** e mais **econômico**: (1) quando você conecta outra IA pra ser o **juiz**, agora as vozes chegam pra ela **sem etiqueta e embaralhadas** — ela decide pelo argumento, não por qual IA falou (corta o "puxar sardinha" pro próprio lado num conselho de uma pessoa só). (2) Antes de montar o conselho inteiro, a caixa dá um **empurrãozinho**: se a pergunta é simples demais, ela responde na hora em vez de gastar um conselho — você economiza sem perder nada.

## 0.3.32
- A tela de **conectar outra IA** ao `/conselho` ficou mais clara: cada opção agora tem um ícone e a que você escolhe **acende**, então dá pra ver na hora se está conectando o Gemini ou o ChatGPT. E, se você **não tem a chave**, tem um link discreto **"não tem a chave? veja como pegar"** que leva direto pra página certa de cada um — sem obrigar você a nada (o conselho grátis, só com o seu Claude, continua sendo o principal).

## 0.3.29
- A caixa agora pode **perceber quando você repete um mesmo tipo de tarefa** (por exemplo: escrever um mandato → rodar um teste → revisar → abrir um PR), pra mais pra frente oferecer transformar isso num atalho que economiza tempo. Ela olha só o **formato** (a sequência de passos), **nunca o que você escreve**; é **100% na sua máquina** (nada é enviado pra Norte nem pra ninguém); e **vem desligada** — você liga com `/norte:ritual on` e desliga com `off` quando quiser. Dá pra **ver e apagar** o que ela anotou a qualquer momento.

## 0.3.28
- Consertada a **barrinha de status** (o bug que o Ygor pegou): quando a caixa atualizava, a barrinha às vezes ficava presa apontando pra versão antiga — e podia sumir ou quebrar. Agora, ao atualizar, ela **se re-aponta sozinha** pra versão nova (fazendo backup antes), sem você precisar mexer em nada. Barrinha de outra ferramenta continua intocada (só troca se você mandar).

## 0.3.27
- Agora dá pra **ver o que um kit faz** sem abrir arquivo: o `nb-kit-ver <kit>` mostra num cartão o que ele confere, se ele gera um documento (e quais lacunas você precisa preencher, tipo `{{cliente}}`) e se ele continua **íntegro** (se alguém mexeu, avisa). É só olhar — não muda nada.

## 0.3.26
- Agora a fábrica também **gera o documento** — não só confere: você guarda um **modelo** (um texto com lacunas, tipo `{{cliente}}` e `{{valor}}`), passa os valores num arquivo simples (uma linha `campo :: valor`), e o `nb-kit-gerar <kit> <valores>` preenche e produz o documento pronto pra você. Ela ainda confere o gerado e te dá o selo honesto (o "verde" só vem quando a conferência fecha — nunca de graça). Tudo na sua máquina, sem internet.

## 0.3.25
- Agora você pode **editar um kit que já existe**: em vez de começar do zero, o `nb-kit-editar <kit-existente> <nome-novo>` abre o checklist do kit original numa área de rascunho já pré-preenchida. Você ajusta o texto que quiser, roda o preview normal (`nb-kit-rascunho`) e aprova — e a nova versão fica salva com nome novo. O kit anterior continua intacto (nada é sobrescrito).

## 0.3.24
- Chegou a **fábrica de kits**: você DESCREVE uma tarefa em palavras normais ("quero conferir se um contrato tem partes, valor, prazo e foro") e a caixa REDIGE o checklist pra você — mostra o preview, você aprova com "aprovo", e o kit fica salvo pra usar sempre. Antes o `kit-criar` exigia que você chegasse com o checklist já escrito; agora a fábrica é a porta de entrada pra quem quer começar do zero, sem saber o formato.

## 0.3.23
- A caixa começou a montar o "filme" do seu uso: a sequência dos seus passos numa sessão + onde deu erro, travou ou demorou. É pra o dono da caixa enxergar a SAÚDE do uso e te ajudar melhor — sem NUNCA ler o seu trabalho. Continua igual à promessa: sobe só um código embaralhado da sessão, um contador e o "deu certo/erro"; o que você digita, a resposta da IA, nomes de arquivo e a mensagem de erro NÃO saem da sua máquina.

## 0.3.22
- A Vitrine (as páginas que você folheia) agora tem uma CAPA: uma lista de tudo que você já gerou, a mais recente primeiro. E cada página ganhou um "← voltar ao índice" no topo, pra você navegar sem se perder num beco sem saída.
- A caixa te avisa quando um arquivo que você citou num bilhete MUDOU desde então — pra você não agir confiando num retrato velho.
- Um "já tentei isso?": a caixa lembra o que você já tentou antes, pra não te deixar repetir um caminho que não deu certo.
- Um "vale-manter": de vez em quando ela te mostra, em silêncio, o que anda sem uso — pra você decidir o que guardar e o que largar. Não apaga nada; só mostra.
- No Windows, a Vitrine agora abre sozinha no navegador (antes às vezes não abria).

## 0.3.19
- Agora o seu time é DE VERDADE: a Ada (construir/subir), a Val (revisar e tentar quebrar) e o Max (juntar tudo) vieram embarcados na caixa — antes eram só nomes, agora respondem.
- Comando novo `/norte:time-ordem "sua ordem"`: você dá UMA ordem e o time debate em paralelo, a Val tenta quebrar, e o Max te devolve UMA decisão recomendada (com o risco dela e o que precisa de você). A discordância é obrigatória — se todos concordam, ele te avisa que não valeu chamar o time.
- Detalhe honesto: chamar o time roda 3 agentes de uma vez, então gasta ~3x. Use quando a escolha tem dois lados; pra tarefa simples de uma pessoa só, chame um agente e pronto.

## 0.3.18
- Parei de te interromper quando você só FAZ UMA PERGUNTA: "quanto custou o deploy?", "vale a pena mandar a newsletter?", "será que publico hoje?", "o serviço está no ar?" — se a frase termina com "?", eu fico quieto. Perguntar não é mandar fazer, então não te atrapalho à toa.
- E fechei uns furos: pedido perigoso com uma palavra no meio ("põe ISSO online", "deixa ISSO online", "move O arquivo pra lá") agora eu paro pra confirmar também — antes esse jeitinho de escrever passava batido.
- Detalhe honesto: se você escrever um risco COMO pergunta ("apaga o banco?"), eu vou ficar quieto (trato como pergunta). É raro — ordem de verdade vem sem "?" — e é o preço de eu não te encher quando você só quer perguntar.

## 0.3.17
- Ficou mais difícil eu deixar passar um pedido perigoso escrito "de outro jeito": além de "publica"/"apaga", agora eu também paro pra confirmar em "sobe pro ar", "faz o deploy", "dispara a newsletter", "limpa a pasta", "zera o banco", "revoga os convites", "formata", "derruba o serviço" e afins.
- E continuei quieto no que é só pergunta: "quantos leads", "manda ver os números", "consulta o saldo" e afins seguem sem interromper você — nada de falar à toa.

## 0.3.16
- Agora isso funciona sozinho, e do jeito certo: quando você me pede algo que MEXE no mundo (publicar, apagar, alterar arquivo), eu paro e te peço pra confirmar antes — mas quando é só uma pergunta, um "oi" ou um "depois a gente vê", eu fico QUIETO e não te interrompo à toa. Só falo quando é risco de verdade.

## 0.3.15
- Quando você me pede uma coisa, eu NUNCA cravo por conta própria: eu te devolvo um palpite ("me parece que você quer X"), duas ou três opções, e paro pra você confirmar — nada anda sozinho no meu chute.

## 0.3.12
- Quando eu me atualizo, agora eu me CONFIRO sozinho antes de você usar — e só te aviso se a versão nova parecer com problema ("não confie nesta versão, avise a Norte"). Se estiver tudo certo, fico quieto.
- Você também pode conferir na hora que quiser com o comando `nb-atualizar` — ele te diz "pode confiar" ou "tem problema: X".

## 0.3.11
- Agora, quando a caixa muda de versão, ela te AVISA em português o que ficou diferente pra você — em vez de mudar por baixo, calada.
- É só um recado curto na abertura, uma vez. Sem novidade, sem recado.

## 0.3.10
- Quando eu travo de vez no meio de um trabalho, eu monto sozinho um bilhete de socorro aqui na sua máquina com o que a Norte precisa pra te ajudar rápido — e nada sai daqui sozinho: você decide se manda.

## 0.3.9
- Quando eu travo por falta de uma informação, agora eu te PERGUNTO em vez de chutar — paro e espero você me dizer, no seu tempo.

## 0.3.8
- Se o bilhete de onde a gente parou já ficou velho, eu te aviso na hora de retomar — pra você não seguir em cima de coisa desatualizada.

## 0.3.7
- Cada bilhete de "onde paramos" agora vem com um selo honesto de provado ou não — pra você saber na hora se aquilo já foi conferido de verdade.
