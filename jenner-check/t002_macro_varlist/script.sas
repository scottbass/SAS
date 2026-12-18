/*=====================================================================
Program Name            : parmv.sas
Purpose                 : Macro parameter validation utility.
                          Returns parmerr=1 and writes ERROR message
                          to log for parameters with invalid values.
SAS Version             : SAS 8.2
Input Data              : N/A
Output Data             : N/A

Macros Called           : None

Originally Written by   : Tom Hoffman
Date                    : 09SEP1996
Program Version #       : 1.0

=======================================================================

Scott Bass (sas_l_739@yahoo.com.au)

This code is licensed under the Unlicense license.
For more information, please refer to http://unlicense.org/UNLICENSE.

This is free and unencumbered software released into the public domain.

Anyone is free to copy, modify, publish, use, compile, sell, or
distribute this software, either in source code form or as a compiled
binary, for any purpose, commercial or non-commercial, and by any
means.

This is original work created by Tom Hoffman.
Placed into the public domain with permission.

=======================================================================

Modification History    :

Programmer              : Tom Hoffman
Date                    : 16MAR1998
Change/reason           : Replaced QTRIM autocall macro with QSYSFUNC
                          and TRIM in order to avoid conflict with the
                          i command line macro.
Program Version #       : 1.1

Programmer              : Tom Hoffman
Date                    : 04OCT1999
Change/reason           : Added _val=NONNEGATIVE. Converted _val=0 1 to
                          map N NO F FALSE OFF --> 0 and Y YES T TRUE
                          ON --> 1. Added _varchk parameter to support
                          variables assumed to be defined before macro
                          invocation.
Program Version #       : 1.2

Programmer              : Tom Hoffman
Date                    : 12APR00
Change/reason           : Changed the word 'parameter' in the message
                          text to 'macro variable' when _varchk=1.
                          Fixed NONNEGATIVE option.
Program Version #       : 1.3

Programmer              : Tom Hoffman
Date                    : 10JUN01
Change/reason           : Added _DEF parameter. Returned S_MSG global
                          macro variable.
Program Version #       : 1.4

=====================================================================*/

/*---------------------------------------------------------------------
Usage:

%macro test;

%local macro parmerr;
%let macro = TEST;

%parmv(INTERVAL,   _req=1,_words=1)
%parmv(IVAR,       _req=1)

%if (%length(&visit) > 7) %then
   %parmv(IVAR,    _msg=SAS name containing 7 or less characters)
;
%parmv(LZERO,      _req=1)
%parmv(UZERO,      _req=1)
%parmv(HIGH,       _req=1,_val=0 1)
%parmv(DAY,        _req=1)
%parmv(PRINT,      _req=1,_val=0 1)

%if (&parmerr) %then %goto quit;
....
%quit:

%mend test;

-----------------------------------------------------------------------
Notes:

=======================================================================
This code was developed by HOFFMAN CONSULTING as part of a FREEWARE
macro tool set. Its use is restricted to current and former clients of
HOFFMAN CONSULTING as well as other professional colleagues. Questions
and suggestions may be sent to TRHoffman@sprynet.com.

Note:  I have received permission from Tom Hoffman to use this macro.
Scott Bass
=======================================================================

The calling macro requires two local variables, PARMERR and MACRO,
where MACRO's value equals the name of the calling macro.

Invoke macro %parmv once for each macro parameter. After the last
invocation branch to the macro's end whenever PARMERR equals 1 (e.g.,
%if (&parmerr) %then %goto quit;).

Macro %parmv can be disabled (except for changing case) by setting the
global macro variable S_PARMV to 0.

Macros using the %parmv tool may not have any parameters in common
with parmv parameters.

Use the _MSG parameter to set parmerr to 1 and issue a message based on
validation criteria within the calling program.

Note that for efficiency reasons, parmv does not validate its own
parameters. Only code valid values for the _REQ, _WORDS, _CASE, and
_VARCHK parameters.

For macros that require 'many' non-parameter macro variables that may
not be defined by the programming environment, consider using the
CHKMVARS macro rather than setting _varchk=1. Both methods will work,
but note that DICTIONARY.MACROS is opened each time that parmv is
invoked with _varchk=1.
--------------------------------------------------------------------*/

%macro parmv
/*---------------------------------------------------------------------
Macro parameter validation utility. Returns parmerr=1 and writes
ERROR message to log for parameters with invalid values.
---------------------------------------------------------------------*/
(_PARM     /* Macro parameter name (REQ)                             */
,_VAL=     /* List of valid values or POSITIVE for any positive      */
           /* integer or NONNEGATIVE for any non-negative integer.   */
           /* When _val=0 1, OFF N NO F FALSE and ON Y YES T TRUE    */
           /* (case insensitive) are acceptable aliases for 0 and 1  */
           /* respectively.                                          */
,_REQ=0    /* Value required? 0=No, 1=Yes.                           */
,_WORDS=0  /* Multiple values allowed? 0=No ,1=Yes                   */
,_CASE=U   /* Convert case of parameter value & _val? U=upper,       */
           /* L=lower,N=no conversion.                               */
,_MSG=     /* When specified, set parmerr to 1 and writes _msg as the*/
           /* last error message.                                    */
,_VARCHK=0 /* 0=Assume that variable defined by _parm exists.        */
           /* 1=Check for existence - issue global statement if not  */
           /* defined (and _req=0).                                  */
,_DEF=     /* Default parameter value when not assigned by calling   */
           /* macro.                                                 */
);

%local _word _n _vl _pl _ml _error _parm_mv;
%global s_parmv s_msg;  /* in case not in global environment */

%*---------------------------------------------------------------------
Initialize error flags, and valid (vl) flag.
----------------------------------------------------------------------;
%if (&parmerr = ) %then %do;
   %let parmerr = 0;
   %let s_msg = ;
%end;
%let _error = 0;

%*---------------------------------------------------------------------
Support undefined values of the _PARM macro variable.
----------------------------------------------------------------------;
%if (&_varchk) %then %do;
   %let _parm_mv = macro variable;
   %if ^%symexist(&_parm) %then %do;
      %if (&_req) %then
         %local &_parm
      ;
      %else
         %global &_parm
      ; ;
   %end;
%end;
%else %let _parm_mv = parameter;

%*---------------------------------------------------------------------
Get lengths of _val, _msg, and _parm to use as numeric switches.
----------------------------------------------------------------------;
%let _vl = %length(&_val);
%let _ml = %length(&_msg);
%if %length(&&&_parm) %then
   %let _pl = %length(%qsysfunc(trim(&&&_parm)));
%else %if %length(&_def) %then %do;
   %let _pl = %length(&_def);
   %let &&_parm = &_def;
%end;
%else %let _pl = 0;

%*---------------------------------------------------------------------
When _MSG is not specified, change case of the parameter and valid
values conditional on the value of the _CASE parameter.
----------------------------------------------------------------------;
%if ^(&_ml) %then %do;
   %let _parm = %upcase(&_parm);
   %let _case = %upcase(&_case);

   %if (&_case = U) %then %do;
      %let &_parm = %qupcase(&&&_parm);
      %let _val = %qupcase(&_val);
   %end;
   %else %if (&_case = L) %then %do;
      %if (&_pl) %then %let &_parm = %qsysfunc(lowcase(&&&_parm));
      %if (&_vl) %then %let _val = %qsysfunc(lowcase(&_val));
   %end;
   %else %let _val = %quote(&_val);

%*---------------------------------------------------------------------
When _val=0 1, map supported aliases into 0 or 1.
----------------------------------------------------------------------;
   %if (&_val = 0 1) %then %do;
      %let _val=%quote(0 (or OFF NO N FALSE F) 1 (or ON YES Y TRUE T));
      %if %index(%str( OFF NO N FALSE F ),%str( &&&_parm )) %then
         %let &_parm = 0;
      %else %if %index(%str( ON YES Y TRUE T ),%str( &&&_parm )) %then
         %let &_parm = 1;
   %end;
%end;

%*---------------------------------------------------------------------
Bail out when no parameter validation is requested
----------------------------------------------------------------------;
%if (&s_parmv = 0) %then %goto quit;

%*---------------------------------------------------------------------
Error processing - parameter value not null

Error 1: Invalid value - not a positive integer
Error 2: Invalid value - not in valid list
Error 3: Single value only
Error 4: Value required.
Error 5: _MSG specified
----------------------------------------------------------------------;
%if (&_ml) %then %let _error = 5;

%*---------------------------------------------------------------------
Macro variable specified by _PARM is not null.
----------------------------------------------------------------------;
%else %if (&_pl) %then %do;

%*---------------------------------------------------------------------
Loop through possible list of words in the _PARM macro variable.
-----------------------------------------------------------------------;
   %if ((&_vl) | ^(&_words)) %then %do;
      %let _n = 1;
      %let _word = %qscan(&&&_parm,1,%str( ));
%*---------------------------------------------------------------------
Check against valid list for each word in macro parameter
----------------------------------------------------------------------;
      %do %while (%length(&_word));

%*---------------------------------------------------------------------
Positive integer check.
----------------------------------------------------------------------;
         %if (&_val = POSITIVE) %then %do;
            %if %sysfunc(verify(&_word,0123456789)) %then
               %let _error = 1;
            %else %if ^(&_word) %then %let _error = 1;
         %end;

%*---------------------------------------------------------------------
Non-negative integer check.
----------------------------------------------------------------------;
         %else %if (&_val = NONNEGATIVE) %then %do;
            %if %sysfunc(verify(&_word,0123456789)) %then
               %let _error = 1;
         %end;

%*---------------------------------------------------------------------
Check against valid list. Note blank padding.
----------------------------------------------------------------------;
         %else %if (&_vl) %then %do;
            %if ^%index(%str( &_val ),%str( &_word )) %then
               %let _error = 2;
         %end;

%*---------------------------------------------------------------------
Get next word from parameter value
-----------------------------------------------------------------------;
         %let _n = %eval(&_n + 1);
         %let _word = %qscan(&&&_parm,&_n,%str( ));
      %end; %* for each word in parameter value;

%*---------------------------------------------------------------------
Check for multiple _words. Set error flag if not allowed.
----------------------------------------------------------------------;
      %if (&_n ^= 2) & ^(&_words) %then %let _error = 3;

   %end; %* valid not null ;

%end; %* parameter value not null ;

%*---------------------------------------------------------------------
Error processing - Parameter value null

Error 4: Value required.
----------------------------------------------------------------------;
%else %if (&_req) %then %let _error = 4;

%*---------------------------------------------------------------------
Write error messages
----------------------------------------------------------------------;
%if (&_error) %then %do;
   %let parmerr = 1;
   %put %str( );
   %put ERROR: Macro %upcase(&macro) user error.;

   %if (&_error = 1) %then %do;
      %put ERROR: &&&_parm is not a valid value for the &_parm &_parm_mv..;
      %put ERROR: Only positive integers are allowed.;
      %let _vl = 0;
   %end;

   %else %if (&_error = 2) %then
      %put ERROR: &&&_parm is not a valid value for the &_parm &_parm_mv..;

   %else %if (&_error = 3) %then %do;
      %put ERROR: &&&_parm is not a valid value for the &_parm &_parm_mv..;
      %put ERROR: The &_parm &_parm_mv may not have multiple values.;
   %end;

   %else %if (&_error = 4) %then
      %put ERROR: A value for the &_parm &_parm_mv is required.;

   %else %if (&_error = 5) %then %do;
      %if (&_parm ^= ) %then
      %put ERROR: &&&_parm is not a valid value for the &_parm &_parm_mv..;
      %put ERROR: &_msg..;
   %end;

   %if (&_vl) %then
      %put ERROR: Allowable values are: &_val..;

   %if %length(&_msg) %then %let s_msg = &_msg;
   %else %let s_msg = Problem with %upcase(&macro) parameter values - see LOG for details.;

%end; %* errors ;

%quit:

%*---------------------------------------------------------------------
Unquote the the parameter value, unless it contains an ampersand or
percent sign.
----------------------------------------------------------------------;
%if ^%sysfunc(indexc(&&&_parm,%str(&%%))) %then
   %let &_parm = %unquote(&&&_parm);

%mend;

/******* END OF FILE *******//*=====================================================================
Program Name            : varlist.sas
Purpose                 : Returns a string containing a space separated 
                          list of variables in a dataset
SAS Version             : SAS 9.3
Input Data              : N/A
Output Data             : N/A

Macros Called           : parmv

Originally Written by   : Scott Bass
Date                    : 06DEC2007
Program Version #       : 1.0

=======================================================================

Scott Bass (sas_l_739@yahoo.com.au)

This code is licensed under the Unlicense license.
For more information, please refer to http://unlicense.org/UNLICENSE.

This is free and unencumbered software released into the public domain.

Anyone is free to copy, modify, publish, use, compile, sell, or
distribute this software, either in source code form or as a compiled
binary, for any purpose, commercial or non-commercial, and by any
means.

=======================================================================

Modification History    :

Programmer              : Scott Bass
Date                    : 07JUL2017
Change/reason           : Added UPCASE parameter
Program Version #       : 1.1

=====================================================================*/

/*---------------------------------------------------------------------
Usage:

%put %varlist(sashelp.shoes);

Outputs the variable list of the source dataset in PDV order.

Often this would be assigned to a macro variable, i.e.
%let varlist=%varlist(sashelp.class)

======================================================================

%put %varlist(sashelp.shoes,upcase=Y);

Same as above but uppercasing the returned variable list;

======================================================================

Error Processing:

%put %varlist(sashelp.doesnotexist);

%put %varlist(sashelp.shoes(keep=Region Subsidiary Sales Returns));
%put %varlist(sashelp.shoes(keep=Region--Returns));
%put %varlist(sashelp.shoes(keep=_character_));
%put %varlist(sashelp.shoes(keep=_numeric_));
%put %varlist(sashelp.shoes (drop=Region Subsidiary Sales Returns));
%put %varlist(sashelp.shoes (drop=Region--Returns));
%put %varlist(sashelp.shoes (drop=_character_));
%put %varlist(sashelp.shoes (drop=_numeric_));

-----------------------------------------------------------------------
Notes:

This macro is a "pure macro" and returns an rvalue.  It must be on the 
right side of an assignment statement, or otherwise used where an 
rvalue is appropriate, eg. %put %varlist(sashelp.class).

Note that dataset options (esp. KEEP= and DROP=) are not allowed.
This is due to a shortcoming in the VARNAME function, since it is 
reading the variable number from the dataset header and not from a
logical PDV.  If you remove the error checking on dataset options
and run the above error checks, you will get warnings from the 
varname function.

---------------------------------------------------------------------*/

%macro varlist
/*---------------------------------------------------------------------
Return a string containing a space separated list of variables in a
dataset.
---------------------------------------------------------------------*/
(DATA          /* Input dataset (REQ)                                */
,UPCASE=N      /* Uppercase the returned variable names? (Opt).     */
               /* Default value is NO.  Valid values are:           */
               /* 0 1 OFF N NO F FALSE and ON Y YES T TRUE          */
               /* OFF N NO F FALSE and ON Y YES T TRUE              */
               /* (case insensitive) are acceptable aliases for     */
               /* 0 and 1 respectively.                             */
);

%local macro parmerr varlist;
%let macro = &sysmacroname;

%* additional error checking ;
%if (%index(%superq(data),%str(%())) %then %do;
   %parmv(_msg=Dataset options are not allowed);
   %goto quit;
%end;

%* check input parameters ;
%parmv(DATA,         _req=1,_words=1,_case=N)
%parmv(UPCASE,       _req=0,_words=0,_case=U,_val=0 1)

%if (&parmerr) %then %goto quit;

%* open dataset for input ;
%let dsid=%sysfunc(open(&data,i));

%* if open failed, abort ;
%if (&dsid le 0) %then %do;
   %parmv(_msg=Unable to open &data);
   %goto quit;
%end;

%do i=1 %to %sysfunc(attrn(&dsid,nvars));
   %let varlist=&varlist %sysfunc(varname(&dsid,&i));
%end;
%let dsid=%sysfunc(close(&dsid));

%if (&upcase) %then %let varlist=%upcase(&varlist);
&varlist

%quit:
%mend;

/******* END OF FILE *******/
/*=====================================================================
Program Name            : count_words.sas
Purpose                 : Returns the number of words delimited by a
                          delimiter or set of delimiters.
SAS Version             : SAS 9.1.3
Input Data              : None
Output Data             : None

Macros Called           : parmv

Originally Written by   : Scott Bass
Date                    : 16APR2011
Program Version #       : 1.0

=======================================================================

Scott Bass (sas_l_739@yahoo.com.au)

This code is licensed under the Unlicense license.
For more information, please refer to http://unlicense.org/UNLICENSE.

This is free and unencumbered software released into the public domain.

Anyone is free to copy, modify, publish, use, compile, sell, or
distribute this software, either in source code form or as a compiled
binary, for any purpose, commercial or non-commercial, and by any
means.

=======================================================================

Modification History    : Original version

=====================================================================*/

/*---------------------------------------------------------------------
Usage:

* Macro Context ;

* default delimiter is a space ;
%put %count_words(foo bar blah);

* specified delimiter ;
%put %count_words(foo ~  bar   ~ blah ~ blech,dlm=~);

* mixed delimiters in a string is ok, just specify multiple delimiters (a space is also allowed) ;
%put %count_words(foo ~  bar   # blah ^ blech xxx,dlm=%str( ~#^));

* should return zero ;
%let foo=;
%put %count_words(&foo);
%put %count_words();

* assign to another macro variable ;
%let foo=%count_words(x y z);
%put *%count_words(x y z)*;
%put *%eval(%count_words(x y z)+2)*;
%put *&foo*;

* Datastep Context ;
data source;
   length string $100;
   infile datalines dsd;
   input string & $char100.;
   datalines;
FOO BAR  BLAH
FOO~BAR ~ BLAH  ~   BLECH
FOO~BAR # BLAH  ^   BLECH XXX
FOO~ ~BAR~ ~BLECH
FOO~~BAR~   ~BLECH
FOO

;
run;

* word count is returned in the hard coded variable _word_count_ (macro default) ;
data word_count;
   set source;
   %count_words(string,dlm=%str( ~^#),context=datastep);
run;

proc print;
run;

-----------------------------------------------------------------------

Notes:

---------------------------------------------------------------------*/

%macro count_words
/*---------------------------------------------------------------------
Returns the number of words delimited by a delimiter or set of
delimiters.
---------------------------------------------------------------------*/
(LIST          /* Input list (Opt).  If blank then zero is returned. */
,VAR=_word_count_
               /* Output variable name for datastep context (Opt).   */
               /* Only required when context=DATASTEP, otherwise it  */
               /* is ignored.                                        */
,DLM=%str( )   /* Delimiter (or delimiters) that define a "word"     */
               /* (REQ).  Default is a blank.                        */
,CONTEXT=MACRO /* Context in which this macro is called (REQ).       */
               /* Default is MACRO.                                  */
               /* Valid values are MACRO and DATASTEP.               */
);

%local macro parmerr;
%let macro = &sysmacroname;

%* check input parameters ;
%parmv(LIST,         _req=0,_words=1,_case=N)
%parmv(CONTEXT,      _req=1,_words=0,_case=U,_val=MACRO DATASTEP)

%if (&parmerr) %then %goto quit;

%* additional error checking ;
%* if context=DATASTEP then VAR is required ;
%if (&context eq DATASTEP) %then %do;
%parmv(VAR,          _req=1,_words=0,_case=N)
%end;

%if (&parmerr) %then %goto quit;

%if (&context eq MACRO) %then %do;
   %local _word_count;
   %let _word_count=1;
   %do %until (%qscan(%superq(list),&_word_count,&dlm) eq );
      %let _word_count=%eval(&_word_count+1);
   %end;
   %let _word_count=%eval((&_word_count-1)-(%superq(list) eq ));
%quote(&_word_count)
%end;
%else
%if (&context eq DATASTEP) %then %do;
   &var=1;
   do until(missing(scan(&list,&var,"&dlm")));
      &var+1;
   end;
   &var=((&var-1)-(missing(&list)));
%end;

%quit:
%* if (&parmerr) %then %abort;

%mend;

/******* END OF FILE *******/
/*=====================================================================
Program Name            : varexist.sas
Purpose                 : Check for the existence of a specified
                          variable, optionally returning attributes.
SAS Version             : Unknown (probably SAS 8.2)
Input Data              : N/A
Output Data             : N/A

Macros Called           : parmv

Originally Written by   : Scott Bass
Date                    : 27APR2007
Program Version #       : 1.0

=======================================================================

Scott Bass (sas_l_739@yahoo.com.au)

This code is licensed under the Unlicense license.
For more information, please refer to http://unlicense.org/UNLICENSE.

This is free and unencumbered software released into the public domain.

Anyone is free to copy, modify, publish, use, compile, sell, or
distribute this software, either in source code form or as a compiled
binary, for any purpose, commercial or non-commercial, and by any
means.

=======================================================================

Modification History    : Original version

=====================================================================*/

/*---------------------------------------------------------------------
Usage:

* Test data ;
data test;
   length dummy1 dummy2 $1 date 5 dummy4 dummy5 8;
   attrib date
      format=date9.
      informat=yymmdd8.
      label="This is a date variable"
   ;
   call missing(of _all_);
   date="01JAN1960"d;
run;

* Variable exists ;
%put EXISTS: %varexist(work.test,date);  * returns varnum, i.e. 3 ;

* Variable does not exist ;
%put EXISTS: %varexist(work.test,doesnotexist);  * returns 0 ;

* Dataset does not exist ;
%put EXISTS: %varexist(doesnotexist,doesnotexist);  * returns 0 ;

* Variable attributes ;
%put VARNUM:   %varexist(work.test,date,num);
%put LENGTH:   %varexist(work.test,date,len);
%put FORMAT:   %varexist(work.test,date,fmt);
%put INFORMAT: %varexist(work.test,date,infmt);
%put LABEL:    %varexist(work.test,date,label);
%put TYPE:     %varexist(work.test,date,type);

-----------------------------------------------------------------------
Notes:

This macro must be used in a context valid for a function call.

It returns an RVALUE, so it must be assigned to a variable,
i.e. be called on the right hand side of an equals sign.

Code copied from various postings to comp.soft-sys.sas.
---------------------------------------------------------------------*/

%macro varexist
/*---------------------------------------------------------------------
Check for the existence of a specified variable, optionally returning
attributes.
---------------------------------------------------------------------*/
(DATA          /* Source dataset (REQ).                              */
,VAR           /* Source variable (REQ).                             */
,INFO          /* Variable attribute (Opt).                          */
               /* If blank, a flag variable is returned indicating   */
               /* if the variable exists.                            */
               /* If specified, the variable attribute is returned.  */
               /* Valid values are:                                  */
               /*    NUM   = variable number                         */
               /*    LEN   = length of variable                      */
               /*    FMT   = format of variable                      */
               /*    INFMT = informat of variable                    */
               /*    LABEL = label of variable                       */
               /*    TYPE  = type of variable (N=numeric,C=character)*/
               /* Default is to return the variable number           */
);

%local macro parmerr dsis rc varnum;
%let macro = &sysmacroname;

%* check input parameters ;
%parmv(DATA,         _req=1,_words=0)
%parmv(VAR,          _req=1,_words=0)
%parmv(INFO,         _req=0,_words=0,_case=U,_val=NUM LEN FMT INFMT LABEL TYPE)

%if (&parmerr) %then %goto quit;

%*---------------------------------------------------------------------
Use the SYSFUNC macro to execute the SCL OPEN, VARNUM,
other variable information and CLOSE functions.
----------------------------------------------------------------------;
%let dsid = %sysfunc(open(&data));

%if (&dsid) %then %do;
   %let varnum = %sysfunc(varnum(&dsid,&var));

   %if (&varnum) %then %do;
      %if (%length(&info)) %then %do;
         %if (&info eq NUM) %then %do;
&varnum
         %end;
         %else %do;
%sysfunc(var&info(&dsid,&varnum))
         %end;
      %end;
      %else %do;
&varnum
      %end;
   %end;

   %else 0;

   %let rc = %sysfunc(close(&dsid));
%end;

%else 0;

%quit:
%mend;

/******* END OF FILE *******//*=====================================================================
Program Name            : squote.sas
Purpose                 : Wrap the argument in single quotes
SAS Version             : SAS 9.3
Input Data              : Text or macro variable
Output Data             : Single quoted text or resolved macro variable


Macros Called           : None

Originally Written by   : Scott Bass
Date                    : 28OCT2016
Program Version #       : 1.0

=======================================================================

Scott Bass (sas_l_739@yahoo.com.au)

This code is licensed under the Unlicense license.
For more information, please refer to http://unlicense.org/UNLICENSE.

This is free and unencumbered software released into the public domain.

Anyone is free to copy, modify, publish, use, compile, sell, or
distribute this software, either in source code form or as a compiled
binary, for any purpose, commercial or non-commercial, and by any
means.

Based on original work by SAS Communities user "Tom".
https://communities.sas.com/t5/SAS-Communities-Library/Not-All-Macro-Language-Elements-Are-Supported-by-the-Macro/ta-p/223904
Used with permission.

=======================================================================

Modification History    : Original version

=====================================================================*/

/*---------------------------------------------------------------------
Usage:

options symbolgen;

%put %squote();

=======================================================================

%put %squote(foo);

=======================================================================

%let mvar=bar;
%put %squote(&mvar);

=======================================================================

%let mvar='blah';
%put %squote(&mvar);

=======================================================================

* unbalanced quote testing ;
* first get a simple %put to work ;
* you may have to restart SAS a lot during this testing ;

* these do not work ;
%let mvar=P.J. O'Briens;            %put &=mvar;
%let mvar=%str(P.J. O'Briens);      %put &=mvar;
%let mvar=%nrstr(P.J. O'Briens);    %put &=mvar;
%let mvar=%quote(P.J. O'Briens);    %put &=mvar;

%let mvar=P.J. O'Briens;            %put %bquote(&mvar);
%let mvar=%str(P.J. O'Briens);      %put %bquote(&mvar);
%let mvar=%nrstr(P.J. O'Briens);    %put %bquote(&mvar);
%let mvar=%quote(P.J. O'Briens);    %put %bquote(&mvar);

* this works ;
%let mvar=%bquote(P.J. O'Briens);   %put &=mvar;
%let mvar=%bquote(P.J. O'Briens);   %put %bquote(&mvar);

* so, for %put to work, the unbalanced quotes must be macro quoted ;
* in the call to %squote ;

* this works because the parameter is macro quoted, ;
* and the %squote macro returns balanced quotation marks ;
* so the %put statement works ;
%let mvar=%bquote(P.J. O'Briens);   %put %squote(&mvar);

* assigning the results of %squote to a macro variable also works ;
* these do not work ;
%let mvar=%str(P.J. O'Briens);
%let newmvar = %squote(%bquote(&mvar));
%put &=newmvar;

%let mvar=%str(P.J. O'Briens);
%let newmvar = %squote(%superq(mvar));
%put &=newmvar;

* but this does ;
%let mvar=%bquote(P.J. O'Briens);
%let newmvar = %squote(&mvar);
%put &=newmvar;

-----------------------------------------------------------------------
Notes:


Compare the functionality of this macro to SAS's %tslit macro.
Besides the hideous hard-to-remember name of SAS's macro,
this macro is "cleaner", especially when symbolgen is active.

---------------------------------------------------------------------*/

%macro squote
/*---------------------------------------------------------------------
Wrap the argument in single quotes.
---------------------------------------------------------------------*/
(VALUE         /* Value to wrap in single quotes (Opt).              */
);

%unquote(%str(%')%qsysfunc(tranwrd(%superq(value),%str(%'),''))%str(%'))
%mend;

/******* END OF FILE *******/

/* caller: exercise the macros above */
%let vars=%varlist(sashelp.class);
%put VARS=&vars;
%let nvars=%count_words(&vars);
%put NVARS=&nvars;
%put HAS_AGE=%varexist(sashelp.class,age);
%put HAS_FOO=%varexist(sashelp.class,foo);
%let mvar=foo;
%put QUOTED=%squote(&mvar);
