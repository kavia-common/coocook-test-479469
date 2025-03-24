use Coocook::Base;

use Template;
use Test2::V0 -no_warnings => 1;
use Test::Builder;

my $tt = Template->new(
    ENCODING     => 'utf8',
    INCLUDE_PATH => 'root/common_templates/',
    PLUGIN_BASE  => 'Coocook::Filter',
    PRE_PROCESS  => 'macros.tt',
);

sub is_tt;    # declare name, implement below

subtest button => sub {
    is_tt '[% button({icon => "edit"}) %]', {} => <<~EOT, "with text";
    <button class="btn btn-primary btn-square d-inline-flex justify-content-center gap-1 "><i class="material-icons">edit</i></button>
    EOT

    is_tt '[% button({text => "foo"}) %]', {} => <<~EOT, "with text";
    <button class="btn btn-primary d-inline-flex justify-content-center gap-1 ">foo</button>
    EOT

    is_tt '[% button({text => "foo", tooltip => {content => "bar"} }) %]', {} => <<~EOT, "with tooltip";
    <span class="" data-bs-toggle="tooltip" data-bs-html="true" data-bs-title="bar"><button class="btn btn-primary d-inline-flex justify-content-center gap-1 ">foo</button></span>
    EOT
};

is_tt '[% display_project({name => "My Project"}) %]', {} => <<EOT, "display_project";
<i class="material-icons md-18">lock</i>&thinsp;My Project
EOT

subtest display_unit => sub {
    my $stash = { unit => { short_name => 'kg', long_name => 'kilograms' } };

    is_tt '[% display_unit(unit) %]',             $stash => "kg (kilograms)", "default";
    is_tt '[% display_unit(unit, {print=>1}) %]', $stash => "kilograms",      "print";
    is_tt '[% display_unit(unit, {html=>1}) %]',  $stash => <<~HTML, "html";
    <abbr title="kilograms">kg</abbr>
    HTML
};

subtest display_value => sub {
    is_tt '[% display_value(123) %]',                   {} => "123";
    is_tt '[% display_value(-123) %]',                  {} => "\N{MINUS SIGN}123";
    is_tt '[% display_value(123, {force_sign=>1}) %]',  {} => "\N{PLUS SIGN}123";
    is_tt '[% display_value(-123, {force_sign=>1}) %]', {} => "\N{MINUS SIGN}123";

    is_tt '[% display_value(1.23456789, {significant_digits=>1}) %]',  {} => "1.23";
    is_tt '[% display_value(-1.23456789, {significant_digits=>1}) %]', {} => "\N{MINUS SIGN}1.23";

    is_tt '[% display_value(1.23456789, {force_sign=>1,significant_digits=>1}) %]',
      {} => "\N{PLUS SIGN}1.23";
};

subtest numerus => sub {
    is_tt '[% numerus(0, "one", "many") %]', {} => "0 many";
    is_tt '[% numerus(1, "one", "many") %]', {} => "1 one";
    is_tt '[% numerus(2, "one", "many") %]', {} => "2 many";

    is_tt '[% numerus(0, "one", "many", {infix=>"of my"}) %]', {} => "0 of my many";
    is_tt '[% numerus(1, "one", "many", {infix=>"of my"}) %]', {} => "1 of my one";
    is_tt '[% numerus(2, "one", "many", {infix=>"of my"}) %]', {} => "2 of my many";

    is_tt '[% numerus(1.23456789, "one", "many" ) %]',                         {} => "1.23456789 many";
    is_tt '[% numerus(1.23456789, "one", "many", {significant_digits=>1}) %]', {} => "1.23 many";
};

subtest table => sub {
    is_tt '[% WRAPPER table length=1 classes="foo bar" %]rows[% END %]', {} => <<~HTML;
    <table class="table foo bar">
        rows
    </table>
    HTML

    is_tt '[% WRAPPER table length=2 classes="foo bar" %]rows[% END %]', {} => <<~HTML;
    <table class="table table-hover foo bar">
        rows
    </table>
    HTML

    is_tt '[% WRAPPER table length=4 classes="foo bar" %]rows[% END %]', {} => <<~HTML;
    <table class="table table-striped table-hover foo bar">
        rows
    </table>
    HTML
};

done_testing;

sub is_tt ( $tt_code, $stash, $expected_output, $name = undef ) {
    local $Test::Builder::Level = $Test::Builder::Level + 1;

    $tt->process( \$tt_code, $stash, \my $output ) or die $tt->error;

    $expected_output =~ m/\n\z/ and $output .= " ";    # heredocs always end with \n

    # TODO test HTML equivalence instead of string equivalence
    for ( $output, $expected_output ) {
        s/\s+/ /gm;    # reduce multiple spaces to one (very basic normalization)
    }

    is $output => $expected_output, $name;
}
