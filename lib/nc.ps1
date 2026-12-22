# nc.ps1: nc -N 127.0.0.1 $port, for bin/vmsh on Windows (no double quotes: it is an argument)
$ErrorActionPreference = 'Stop';
$c = New-Object Net.Sockets.TcpClient('127.0.0.1', $port);
$s = $c.GetStream();
$i = [Console]::OpenStandardInput();
$o = [Console]::OpenStandardOutput();
$r = $s.CopyToAsync($o);
$i.CopyTo($s);
$c.Client.Shutdown('Send');
$r.Wait();
$o.Flush();
