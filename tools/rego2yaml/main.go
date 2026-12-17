// Command rego2yaml converts Minder rule types written as .rego files
// (with a "# METADATA" block) into plain YAML rule types, so that
// `mindev ruletype test -r` can read them. It uses Minder's own
// pkg/fileconvert, the same code `minder apply` uses for .rego files.
package main

import (
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/mindersec/minder/pkg/fileconvert"
	"gopkg.in/yaml.v3"
)

func main() {
	outDir := flag.String("o", "rules", "output directory")
	flag.Parse()

	if err := os.MkdirAll(*outDir, 0o755); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}

	failed := false
	for _, in := range flag.Args() {
		if err := convert(in, *outDir); err != nil {
			fmt.Fprintf(os.Stderr, "%s: %v\n", in, err)
			failed = true
		}
	}
	if failed {
		os.Exit(1)
	}
}

func convert(in, outDir string) error {
	dec, closer := fileconvert.DecoderForFile(nil, in)
	if dec == nil {
		return fmt.Errorf("unsupported or unreadable file")
	}
	defer closer.Close()

	res, err := fileconvert.ReadResource(dec)
	if err != nil {
		return fmt.Errorf("reading resource: %w", err)
	}

	name := strings.TrimSuffix(filepath.Base(in), filepath.Ext(in))
	out, err := os.Create(filepath.Join(outDir, name+".yaml"))
	if err != nil {
		return err
	}
	defer out.Close()

	enc := yaml.NewEncoder(out)
	enc.SetIndent(2)
	defer enc.Close()
	return fileconvert.WriteResource(enc, res)
}
