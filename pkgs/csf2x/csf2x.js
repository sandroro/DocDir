#!/usr/bin/env node

const xlsx = require('xlsx');
var program = require('commander');
program.usage('outputs');
program.parse(process.argv);

var sheets = JSON.parse(require('fs').readFileSync(0, 'utf-8'));
Object.keys(sheets).forEach(function(sheet) { sheets[sheet] = xlsx.utils.aoa_to_sheet(sheets[sheet]);});

const wb = { SheetNames: Object.keys(sheets) , Sheets: sheets };

program.args.forEach(function(output) {
  xlsx.writeFile(wb, output);
  // xlsx >= 0.19 ends CSV without a newline
  if (output.endsWith('.csv')) require('fs').appendFileSync(output, '\n');
})
