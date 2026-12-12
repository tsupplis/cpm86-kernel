#include "stdio.h"



#include "ctype.h"
#include "errno.h"




#include "common.h"



#include "ebuf.h"



#include "ewin.h"



#include "ekey.h"



#include "ehelp.h"



#include "ecmdblk.h"



#include "ecmdio.h"




BOOLEAN
filecmd()
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BYTE *s;

	if (!ask("File", MAXFNAME, "", &s))
		return(FALSE);
	toupr(s, buffer[curbuf].bfile);
	return(TRUE);
}




VOID
bufcmd()
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BYTE *s;
	TBUFNUM b, bi;

	while (TRUE) {
		if (!ask("Buffer number or file", MAXFNAME, "", &s))
			return;
		if (strlen(s) > 1 || !ctoi(s, &b) || b < B1 || b > B4) {
			b = BNONE;
			for (bi = B1; bi <= B4; bi++)
				if (STREQ(s, buffer[bi].bfile)) {
					b = bi;
					break;
				}
			if (b == BNONE) {
				Wmsg("No buffer has that file");
				continue;
			}
		}
		Wchgbuf(b);
		return;
	}
}




VOID
readfile(name, fresh)
char name[];
BOOLEAN fresh;
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BOOLEAN first, readok, havemsg, splitline;
	WORD len, c;
	char s[MAXPOS + 1];
	FILE *fil;
	TLINENUM seekplace;

	readok = FALSE;
	havemsg = FALSE;
	splitline = FALSE;
	if (fresh)
		seekplace = 1;
	else
		seekplace = buffer[curbuf].blnum + 1;
	changed = TRUE;
	Wsave();
	Wselect(WNONE);
	Whome();
	if (STREQ(name, "") || (fil = fopen(name, "r")) == NULL) {
		havemsg = TRUE;
		if (fresh && *name && errno != ENOENT)
			buffer[curbuf].partial = TRUE;
		Wmsg("Can't open ");
		Wmsgx(name);
		if (fresh && !buffer[curbuf].partial)
			Wmsgx("; new file assumed");
	}
	else {
		Wmsg("Reading ");
		Wmsgx(name);
		first = fresh;
		Whome();
		/* Hold the next character so a full line followed by a newline
		   produces one editor line, even at exactly MAXPOS bytes. */
		c = agetc(fil);
		while (c != EOF) {
			len = 0;
			while (c != EOF && c != '\n' && len < MAXPOS) {
				s[len++] = c;
				c = agetc(fil);
			}
			s[len] = '\0';
			if (c == '\n')
				c = agetc(fil);
			else if (c != EOF)
				splitline = TRUE;
			Blapp(s);
			if (Bfull)
				break;
			if (first) {
				first = FALSE;
				Bseek(1, LEFT);
				Bldel(FALSE);
			}
		}
		readok = ferror(fil) == 0;
		if (fresh && (Bfull || !readok))
			buffer[curbuf].partial = TRUE;
		fclose(fil);
	}
	Bseek(seekplace, LEFT);
	Wrestore();
	Wshow(1, MAXINT);
	if (!Bfull && !havemsg)
		if (readok)
			Wmsg(splitline ? "Read OK; long lines split" : "Read OK");
		else
			Wmsg("Read error");
}




VOID
edit(name)
BYTE name[];
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	if (!modcheck(curbuf))
		return;

	if (STREQ(name, "")) {
		if (!filecmd())
			return;
		Breset(Bfname());
	}
	else
		Breset(name);

	readfile(Bfname(), TRUE);

	clearmarks();

	buffer[curbuf].bmod = FALSE;

}




VOID
readin()
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BYTE savefile[MAXFNAME + 1], thisfile[MAXFNAME + 1];
	BYTE *text;
	TBUFFER *b = &buffer[curbuf];

	if (b->blast == 1 && STREQ(b->bfile, "") && b->bmod == FALSE) {
		text = Blgetcur();
		if (strlen(text) == 0) {
			edit("");
			return;
		}
	}
	strcpy(savefile, b->bfile);
	if (!filecmd())
		return;
	strcpy(thisfile, b->bfile);
	strcpy(b->bfile, savefile);
	readfile(thisfile, FALSE);
}




/* Return 1 for a readable file, 0 for a missing file, -1 on error.
   Never treat a locked file or an I/O failure as permission to replace it. */
static WORD
fileexists(name)
char *name;
{
	FILE *fp;
	fp = fopen(name, "r");
	if (fp == NULL)
		return errno == ENOENT ? 0 : -1;
	return fclose(fp) == 0 ? 1 : -1;
}

/* Reserve the scratch name before writing. Concurrent's Make File rejects
   an existing FCB atomically. Plain CP/M-86 needs the preceding existence
   check. Open the reserved file without truncating or recreating it. */
static FILE *
scratch(name)
BYTE *name;
{
	BYTE fcb[36], *p;
	WORD i, fd;
	FILE *fp, *fdopen();
	if (fileexists(name) != 0)
		return NULL;
	setmem(fcb, sizeof(fcb), 0);
	setmem(fcb + 1, 11, ' ');
	p = name;
	if (p[1] == ':') {
		if (*p < 'A' || *p > 'P')
			return NULL;
		fcb[0] = *p - 'A' + 1;
		p += 2;
	}
	for (i = 1; i <= 8 && *p && *p != '.'; i++) {
		if (*p <= ' ' || *p == '?' || *p == '*' || *p == ':' || *p == '/')
			return NULL;
		fcb[i] = *p++;
	}
	if (i == 1 || *p++ != '.')
		return NULL;
	for (i = 9; i <= 11 && *p; i++)
		fcb[i] = *p++;
	if (*p || __BDOS(22, fcb) == 255)
		return NULL;
	if (__BDOS(16, fcb) == 255)
		return NULL;
	fd = open(name, 1);
	if (fd >= 0) {
		fp = fdopen(fd, "w");
		if (fp != NULL)
			return fp;
		close(fd);
	}
	unlink(name);
	return NULL;
}

/* Write the complete replacement in the same directory as the original.
   Do not reuse a scratch file left by another edit or failed recovery. */
VOID
writeout()
{
	TLINENUM i;
	BYTE *s;
	FILE *fil;
	char filename[MAXFNAME + 1], backname[MAXFNAME + 5], temp[MAXFNAME + 5];
	WORD dot, original, backup;
	BOOLEAN err;
	strcpy(filename, Bfname());
	while (STREQ(filename, "")) {
		if (!filecmd())
			return;
		strcpy(filename, Bfname());
	}
	/* Refusing every existing destination also protects drive aliases and
	   backup names. A new filename lets the user salvage the loaded text. */
	if (buffer[curbuf].partial && fileexists(filename) != 0) {
		Wmsg("Incomplete load; use a new filename");
		return;
	}
	for (dot = strlen(filename); dot > 0 && filename[dot] != '.'; dot--)
		;
	if (dot == 0)
		dot = strlen(filename);
	/* Avoid wildcard operations or aliases produced by truncating an extension. */
	if (strlen(filename + dot) > 4) {
		Wmsg("Invalid file extension");
		return;
	}
	for (i = dot + 1; i < strlen(filename); i++) {
		if (filename[i] <= ' ' || filename[i] == '?' || filename[i] == '*' ||
		    filename[i] == ':' || filename[i] == '/') {
			Wmsg("Invalid file extension");
			return;
		}
	}
	strcpy(backname, filename);
	backname[dot] = 0;
	strcpy(temp, backname);
	strcat(backname, STREQ(filename + dot, ".BAK") ? ".BK1" : ".BAK");
	strcat(temp, STREQ(filename + dot, ".$$$") ? ".$$1" : ".$$$");
	fil = scratch(temp);
	if (fil == NULL) {
		Wmsg("Cannot create temporary file");
		return;
	}
	Wmsg("Writing ");
	Wmsgx(filename);
	err = FALSE;
	for (i = 1; (s = Blget(i)) != NULL; i++) {
		if (fputs((const char *)s, fil) == EOF || aputc('\n', fil) == EOF) {
			err = TRUE;
			break;
		}
	}
	if (fputc('\32', fil) == EOF || ferror(fil))
		err = TRUE;
	if (fclose(fil) != 0)
		err = TRUE;
	if (err) {
		unlink(temp);
		Wmsg("Write error");
		return;
	}
	original = fileexists(filename);
	if (original < 0 || (original && buffer[curbuf].partial)) {
		unlink(temp);
		Wmsg("Cannot check original");
		return;
	}
	if (original) {
		backup = fileexists(backname);
		if (backup < 0 || (backup && unlink(backname) != 0) ||
		    rename(filename, backname) != 0) {
			unlink(temp);
			Wmsg("Cannot back up original");
			return;
		}
	}
	if (rename(temp, filename) != 0) {
		if (original && rename(backname, filename) != 0) {
			Wmsg("Original saved as ");
			Wmsgx(backname);
		} else {
			unlink(temp);
			Wmsg("Cannot install new file");
		}
		return;
	}
	buffer[curbuf].bmod = FALSE;
	Wmsg("Written OK");
}


BOOLEAN
ask(prompt, limit, deflt, reply)
BYTE prompt[], deflt[];
TPOS limit;
BYTE **reply;
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	TKEY k;
	BYTE c;
	BYTE nprompt[81];
	BOOLEAN done, result, first;
	WORD len;

	if (prompt[1] == '>')
		helpset(">");
	else
		helpset(prompt);
	Wsave();
	Wselect(WC);
	Breset("");
	strcpy(nprompt, deflt);
	Blapp(nprompt);
	Bseek(1, LEFT);
	Bldel(FALSE);
	Blapp("");
	strcpy(nprompt, prompt);
	c = nprompt[strlen(nprompt) - 1];
	if (c != '>' && c != ' ')
		strcat(nprompt, ": ");
	Wlabel(nprompt);
	done = FALSE;
	first = TRUE;
	while (!done) {
		Wcursor(FALSE);
		Wshow(1, MAXINT);
 		Woncursor(TRUE);
		if (first) {
			first = FALSE;
			VDsync();
			update_phys();
		}
		intensify(TRUE);
		k = keyhit(&c);
		Woncursor(FALSE);
		intensify(FALSE);
		switch (k) {
		case KUP:
			Btravel(UP);
			break;
		case KDOWN:
			Btravel(DOWN);
			break;
		case KLEFT:
			Btravel(LEFT);
			break;
		case KRIGHT:
			Btravel(RIGHT);
			break;
		case KHOME:
			Bseek(1, LEFT);
			break;
		case KDOWNHOME:
			Bseek(MAXINT, RIGHT);
			break;
		case KBGN:
			Bseek(Bline(), LEFT);
			break;
		case KEND:
			Bseek(Bline(), RIGHT);
			break;
		case KDC:
			Bcdel();
			break;
		case KDL:
			Bldel(FALSE);
			break;
		case KREPLMARK:
			Bcins(REPLMARK);
			break;
		case KENTER:
			*reply = Blgetcur();
			if (strlen(*reply) <= limit) {
				result = TRUE;
				done = TRUE;
				break;
			}
			Wmsg("Response too long");
			break;
		case KLIT:
			if (c == '\b') {
				if (Btravel(LEFT))
					Bcdel();
			}
			else
				Bcins(c);
			break;
		case KHELP:
			helpcmd();
			Wlabel(nprompt);
			changed = TRUE;
			break;
		case KQUIT:
			result = FALSE;
			done = TRUE;
			break;
		default:
			Wmsg("Invalid command");
		}
	}
	Wlabel("");
	Wrestore();
	helpset("default");
	return(result);
}




BOOLEAN
askint(prompt, mn, mx, n)
BYTE prompt[];
WORD mn, mx, *n;
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BYTE *s;

	while (TRUE) {
		if (!ask(prompt, 6, "", &s))
			return(FALSE);
		if (!ctoi(s, n))
			Wmsg("Number required");
		else if (*n < mn || *n > mx)
			Wmsg("Out of range");
		else {
			Wmsg("");
			return(TRUE);
		}
	}
}




BOOLEAN
confirm(aprompt)
BYTE aprompt[];
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BYTE *reply;
	BYTE prompt[81];

	strcpy(prompt, aprompt);
	strcat(prompt, " (y/n)? ");
	while (TRUE) {
		if (!ask(prompt, 1, "", &reply))
			return(FALSE);
		if (strlen(reply) != 1 || (toupper(reply[0]) != 'Y') &&
		  toupper(reply[0]) != 'N') {
			Wmsg("Invalid response");
			continue;
		}
		Wmsg("");
	  	return(toupper(reply[0]) == 'Y');
	}
}




BOOLEAN
modcheck(b)
TBUFNUM b;
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	BYTE *reply;

	if (buffer[b].bmod)
		return(confirm("OK to lose changes"));
	return(TRUE);
}




BOOLEAN
bufopen(mustcheck)
BOOLEAN mustcheck;
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	Bseek(1, LEFT);
	Wcursor(FALSE);
	if (mustcheck && !modcheck(curbuf))
		return(FALSE);
	Breset("");
	Wsave();
	Wselect(WNONE);
	return(TRUE);
}




VOID
bufwrite(s)
BYTE s[];
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	Blapp(s);
}




VOID
bufclose()
/****************************************************************/
/*								*/
/*								*/
/****************************************************************/
{
	Bseek(1, LEFT);
	if (buffer[curbuf].blast > 1)
		Bldel(FALSE);
	buffer[curbuf].bmod = FALSE;
	Wrestore();
	changed = TRUE;
	Wshow(1, MAXINT);
}
                                                                                                                                                                                                                                                                                                                                                                      