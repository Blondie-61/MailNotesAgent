MailNotes Agent verwendet projektlokal MWASoftware/IndySecOpenSSL
mit OpenSSL 3.x.

Vor dem Setup-Build hier die Win64-DLLs ablegen:

  libssl-3-x64.dll
  libcrypto-3-x64.dll

Die DLLs werden vom Setup neben MailNotesAgent.exe installiert.
OpenSSL selbst stellt keine offiziellen Windows-Binaerpakete bereit;
verwende eine vertrauenswuerdige Win64-Distribution und halte beide DLLs
aus demselben OpenSSL-Build zusammen.
