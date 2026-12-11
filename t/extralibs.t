use strict;
use warnings;
use lib "t/lib";
use Config;
use ExtUtils::MM;
use MakeMaker::Test::Utils qw( in_dir make make_run run_ok slurp write_file );

use Test::More
    $^O eq "VMS"
    ? ( skip_all => "VMS writes extralibs.ld with its own static_lib" )
    : ( !MM->can_run(make()) and $ENV{PERL_CORE} and $Config{usecrosscompile} )
    ? ( skip_all => "cross-compiling and make not available" )
    : ( tests => 9 );

our $TODO;

run();
exit;

sub run {
    my $mm = bless { NAME => "Foo", MAKE => $Config{make}, PARENT_NAME => "", PERL_SRC => "" }, "MM";
    $mm->init_INST;
    $mm->init_PERL;
    $mm->init_tools;
    $mm->init_DIRFILESEP;

    my $unix_libs = '-L"/opt/my libs/lib" -lfoo';
    my $written = files_written_for( $mm, $unix_libs );
    {
        local $TODO = 'the shell strips the quotes from "$(EXTRALIBS)"';
        is $written->{"auto/extralibs.ld"}, "$unix_libs\n",
            "extralibs.ld keeps the quotes around a -L path with spaces";
        is $written->{"perl_src/ext.libs"}, "$unix_libs\n",
            "ext.libs keeps the quotes around a -L path with spaces";
    }

    SKIP: {
        skip "EXTRALIBS only has backslashes on Windows", 3
            unless $^O eq "MSWin32";

        my $win32_libs = join " ",
            '"C:\Program Files (x86)\Windows Kits\10\lib\um\x64\userenv.lib"',
            '"C:\Program Files (x86)\Windows Kits\10\lib\um\x64\winhttp.lib"';
        my $written = files_written_for( $mm, $win32_libs );
        local $TODO = 'the shell strips the quotes from "$(EXTRALIBS)"';
        is $written->{"auto/extralibs.ld"}, "$win32_libs\n",
            "extralibs.ld keeps the quotes around Windows paths with spaces";
        is $written->{"perl_src/ext.libs"}, "$win32_libs\n",
            "ext.libs keeps the quotes around Windows paths with spaces";
    }

    $written = files_written_for( $mm, "" );
    is $written->{"auto/extralibs.ld"}, "\n", "extralibs.ld is written without EXTRALIBS";
    ok !exists $written->{"perl_src/ext.libs"}, "ext.libs is left alone without EXTRALIBS";

    return;
}

sub files_written_for {
    my ( $mm, $extralibs ) = @_;

    my $makefile = join "\n",
        map( "$_=$mm->{$_}", qw( PERL ABSPERL ABSPERLRUN ECHO NOECHO DIRFILESEP ) ),
        "PERL_SRC=perl_src", "EXTRALIBS=$extralibs", "DFSEP=\$(DIRFILESEP)",
        $mm->specify_shell, "all :", do {
            local $mm->{EXTRALIBS} = $extralibs;
            local $mm->{PERL_SRC}  = "perl_src";
            $mm->static_lib_closures("auto");
        };

    return in_dir {
        mkdir $_ for qw( auto perl_src );
        write_file( "Makefile", $makefile );
        run_ok(make_run());
        return +{ map +( $_ => slurp $_ ), grep -e, qw( auto/extralibs.ld perl_src/ext.libs ) };
    };
}
